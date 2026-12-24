import Foundation
import XCTest

final class LocalRadarCacheTests: XCTestCase {
    private typealias Lease = LocalRadarLease
    private let codes = ["100", "407", "424", "970", "209", "802", "103", "104", "105"]

    private final class Time: @unchecked Sendable {
        private let lock = NSLock()
        private var elapsed: TimeInterval = 100
        private var wall: TimeInterval = 1_796_638_801
        var date: Date { lock.withLock { Date(timeIntervalSince1970: wall) } }
        func clock(boot: UUID? = WeatherImageryTime.systemBoot, trusted: Bool = true) -> SatelliteRefreshClock {
            SatelliteRefreshClock(now: { self.date }, boot: boot, trusted: trusted,
                                  instant: { self.lock.withLock { self.elapsed } })
        }
        func advance(_ amount: TimeInterval, shift: TimeInterval? = nil) {
            lock.withLock { elapsed += amount; wall += shift ?? amount }
        }
    }

    private final class Transport: WeatherImageryHTTPTransport, @unchecked Sendable {
        private let lock = NSLock()
        private var calls = 0
        var count: Int { lock.withLock { calls } }
        let time: Time
        let before: @Sendable (Bool) async throws -> Void

        init(_ time: Time, before: @escaping @Sendable (Bool) async throws -> Void = { _ in }) {
            self.time = time
            self.before = before
        }

        func data(for request: URLRequest, maximumBytes: Int, acceptedMIMETypes: Set<String>,
                  accountBytes: (@Sendable (Int) throws -> Void)?) async throws -> WeatherImageryHTTPBody {
            let list = acceptedMIMETypes.contains("application/json")
            lock.withLock { calls += 1 }
            try await before(list)
            let data = list ? Data("[\(Int(time.date.timeIntervalSince1970))]".utf8) : LocalRadarTestData.webp
            try accountBytes?(data.count)
            return .init(data: data, mimeType: list ? "application/json" : "image/webp")
        }
    }

    private final class Fixture: Sendable {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store: LocalRadarStore
        let time = Time()
        let transport: Transport
        let coordinator: LocalRadarRefreshCoordinator
        let ids: [UUID]
        let leases: [Lease]
        let catalog: URL

        init(_ codes: [String]) throws {
            let resolver = try WidgetTownshipResourceLoader().load(bundle: Bundle(for: LocalRadarCacheTests.self))
            catalog = root.appendingPathComponent("WidgetSnapshots/location-catalog.json")
            try FileManager.default.createDirectory(at: catalog.deletingLastPathComponent(), withIntermediateDirectories: true)
            let locations = resolver.directory.townships.map {
                ["regionCode": $0.regionCode, "displayName": $0.displayName,
                 "administrativeAreaName": $0.administrativeAreaName, "latitude": $0.latitude,
                 "longitude": $0.longitude] as [String: Any]
            }
            try JSONSerialization.data(withJSONObject: ["schemaVersion": 1, "locations": locations]).write(to: catalog)
            let storage = LocalRadarStore(containerURL: root, resolver: resolver)
            store = storage
            transport = Transport(time)
            coordinator = .init(store: storage, transport: transport, clock: time.clock())
            ids = codes.map { _ in UUID() }
            let configured = try storage.reconcile(Dictionary(uniqueKeysWithValues: zip(ids, codes.map {
                WidgetLocationTarget.saved(regionCode: $0)
            })))
            leases = try ids.map { try XCTUnwrap(configured[$0]) }
        }

        deinit { try? FileManager.default.removeItem(at: root) }

        func view(_ index: Int) throws -> LocalRadarViewport {
            let town = try XCTUnwrap(store.town(leases[index]))
            return try XCTUnwrap(LocalRadarViewport(township: town, fallback: false, family: .medium, width: 676, height: 316))
        }
        func read(_ index: Int) throws -> LocalRadarObservation? {
            try store.cached(leases[index], source: LocalRadarSource(view(index)), at: time.date)
        }
        func refresh(_ index: Int = 0, using other: LocalRadarRefreshCoordinator? = nil) async -> LocalRadarRefreshResult {
            await (other ?? coordinator).refresh(leases[index], family: .medium, width: 676, height: 316)
        }
    }

    func testEightTargetsReuseAcrossSizesAndEvictOnlyRetiredOwners() async throws {
        let f = try Fixture(Array(codes.prefix(8)))
        var expected = 0
        for i in 0..<8 {
            let first = await f.refresh(i)
            XCTAssertEqual(first.outcome, .refreshed)
            expected += try f.view(i).grid.tiles.count + 1
            XCTAssertEqual(f.transport.count, expected)
            for (family, w, h) in [(LocalRadarViewport.Family.large, 700, 730), (.small, 316, 316),
                                   (.extraLarge, 1298, 618), (.large, 676, 708)] {
                let next = await f.coordinator.refresh(f.leases[i], family: family, width: w, height: h)
                XCTAssertEqual(next.frame?.viewport.family, family)
                XCTAssertEqual(next.frame?.viewport.width, w)
                XCTAssertEqual(next.frame?.observation, first.frame?.observation)
                XCTAssertEqual(next.frame?.hasVisibleEchoes, true)
                XCTAssertEqual(f.transport.count, expected)
            }
        }
        var all = Dictionary(uniqueKeysWithValues: zip(f.ids, codes.map { WidgetLocationTarget.saved(regionCode: $0) }))
        let ninth = UUID()
        all[ninth] = .saved(regionCode: codes[8])
        XCTAssertNil(try f.store.reconcile(all)[ninth])
        all[f.ids[0]] = nil
        let added = try XCTUnwrap(f.store.reconcile(all)[ninth])
        XCTAssertEqual(added.slot, f.leases[0].slot)
        XCTAssertNil(f.store.town(f.leases[0]))
        XCTAssertNil(try f.store.cached(added, source: LocalRadarSource(f.view(1)), at: f.time.date))
        for i in 1..<8 { XCTAssertNotNil(try f.read(i)) }
        let result = await f.coordinator.refresh(added, family: .medium, width: 676, height: 316)
        XCTAssertEqual(result.outcome, .refreshed)
        XCTAssertNil(try RadarObservationStore(containerURL: f.root).loadLatest())
    }

    func testRejectUnknownRemovedCurrentAndABA() async throws {
        let f = try Fixture(["100"])
        let id = f.ids[0]
        for target in [WidgetLocationTarget.currentLocation, .invalid(identifier: "region:../"),
                       .saved(regionCode: "000"), .saved(regionCode: "1000")] {
            XCTAssertTrue(try f.store.reconcile([id: target]).isEmpty)
        }
        let previous = try XCTUnwrap(f.store.reconcile([id: .saved(regionCode: "100")])[id])
        _ = try f.store.reconcile([id: .saved(regionCode: "407")])
        let new = try XCTUnwrap(f.store.reconcile([id: .saved(regionCode: "100")])[id])
        XCTAssertNotEqual(previous.generation, new.generation)
        XCTAssertNotEqual(previous.epoch, new.epoch)
        XCTAssertNil(f.store.town(previous))
        try Data(#"{"schemaVersion":1,"locations":[]}"#.utf8).write(to: f.catalog)
        XCTAssertNil(f.store.town(new))
        let rejected = await f.coordinator.refresh(new, family: .medium, width: 676, height: 316)
        XCTAssertNil(rejected.frame)
        XCTAssertEqual(f.transport.count, 0)
    }

    func testDualSlotRecoveryAndInvalidSource() async throws {
        let f = try Fixture(["100", "209"])
        let first = await f.refresh()
        f.time.advance(1200)
        let second = await f.refresh()
        XCTAssertNotEqual(first.frame?.observation, second.frame?.observation)
        let slots = f.store.files(f.leases[0].slot).slots
        let bytes = try Data(contentsOf: slots[1])
        XCTAssertNil(try f.store.cached(f.leases[0], source: LocalRadarSource(f.view(1)), at: f.time.date))
        for damaged in [Data(bytes.dropLast()), Data(bytes.reversed()), Data(repeating: 0, count: 61 * 1024)] {
            try damaged.write(to: slots[1])
            XCTAssertEqual(try f.read(0)?.observation, first.frame?.observation)
        }
        try Data().write(to: slots[0])
        XCTAssertNil(try f.read(0))
    }

    func testContendedWriterOnlyReadsSameValidCache() async throws {
        let f = try Fixture(["100"])
        let seed = await f.refresh()
        let writer = try XCTUnwrap(f.store.acquire(f.leases[0]))
        let count = f.transport.count
        let busy = await f.refresh()
        XCTAssertEqual(busy.outcome, .lockContention)
        XCTAssertEqual(busy.frame?.png, seed.frame?.png)
        XCTAssertEqual(f.transport.count, count)
        withExtendedLifetime(writer) {}
    }

    func testWriterOpenFailureOnlyReadsSameValidCache() async throws {
        let f = try Fixture(["100"])
        let seed = await f.refresh()
        let count = f.transport.count
        let lock = f.store.files(f.leases[0].slot).coordinationDirectory.appendingPathComponent("refresh.lock")
        try FileManager.default.removeItem(at: lock)
        try FileManager.default.createDirectory(at: lock, withIntermediateDirectories: false)
        f.time.advance(1800)
        let stale = await f.refresh()
        XCTAssertEqual(stale.outcome, .storageFailure)
        XCTAssertTrue(stale.stale)
        XCTAssertEqual(stale.frame?.observation, seed.frame?.observation)
        f.time.advance(1800)
        let expired = await f.refresh()
        XCTAssertNil(expired.frame)
        XCTAssertEqual(f.transport.count, count)
    }

    func testOfflineBackoffIsLocalAndDoesNotRenewObservation() async throws {
        let f = try Fixture(["100", "407"])
        let first = await f.refresh()
        f.time.advance(1200)
        let offline = Transport(f.time) { _ in throw URLError(.notConnectedToInternet) }
        let result = await f.refresh(using: .init(store: f.store, transport: offline, clock: f.time.clock()))
        XCTAssertEqual(result.outcome, .transientNetworkFailure)
        XCTAssertEqual(offline.count, 2)
        XCTAssertEqual(result.frame?.observation, first.frame?.observation)
        let other = await f.refresh(1)
        XCTAssertEqual(other.outcome, .refreshed)
        f.time.advance(2399)
        let held = await f.refresh()
        XCTAssertTrue(held.stale)
        XCTAssertEqual(held.outcome, .throttled)
        f.time.advance(1)
        let next = await f.refresh()
        XCTAssertEqual(next.outcome, .refreshed)
    }

    func testSharedHoldDuringPermitWaitPreservesLocalReservationAndFailures() async throws {
        for seconds in [60, 1_800] {
            let fixture = try Fixture(["100"])
            let failure = Transport(fixture.time) { _ in throw WeatherImageryTileError.httpStatus(503) }
            let failing = LocalRadarRefreshCoordinator(store: fixture.store, transport: failure, clock: fixture.time.clock())
            let failed = await fixture.refresh(using: failing)
            XCTAssertEqual(failed.outcome, .transientNetworkFailure)
            fixture.time.advance(2_400)

            let permits = WeatherImageryNetworkPermits.shared
            let occupied = expectation(description: "all three permits held")
            occupied.expectedFulfillmentCount = 3
            let holders = (0..<3).map { _ in
                Task {
                    try await permits.withPermit {
                        occupied.fulfill()
                        try await Task.sleep(nanoseconds: 10_000_000_000)
                    }
                }
            }
            defer { for holder in holders { holder.cancel() } }
            await fulfillment(of: [occupied], timeout: 2)
            let queued = Task { await fixture.refresh() }
            try await waitFor { await permits.waitingCount == 1 }
            let time = await fixture.time.clock().timelineTime()
            let hold = RadarServerHold(containerURL: fixture.root)
            let duration = TimeInterval(seconds)
            _ = try hold.deadline(at: time, receiving: .init(relative: [(time.instant + duration, nil)]))
            for holder in holders { holder.cancel() }
            let result = await queued.value
            XCTAssertEqual(result.outcome, .throttled)
            XCTAssertEqual(fixture.transport.count, 0)
            let state = try XCTUnwrap(fixture.store.acquire(fixture.leases[0])).attempt()
            XCTAssertEqual(state.failures, 1)
            XCTAssertEqual(state.eligibleAt, time.effective.addingTimeInterval(1_200))
            XCTAssertEqual(try hold.deadline(at: time), time.effective.addingTimeInterval(duration))
            fixture.time.advance(1_199)
            let early = await fixture.refresh()
            XCTAssertEqual(early.outcome, .throttled)
            fixture.time.advance(1)
            if seconds > 1_200 {
                let deferred = await fixture.refresh()
                XCTAssertEqual(deferred.outcome, .throttled)
                fixture.time.advance(duration - 1_200)
            }
            XCTAssertEqual(fixture.transport.count, 0)
            let due = await fixture.refresh()
            XCTAssertEqual(due.outcome, .refreshed)
            XCTAssertNotNil(due.frame)
        }
    }

    func testSharedRelativeAndAbsoluteRetrySurviveReconstructionAndClockChanges() async throws {
        for absolute in [false, true] {
            let f = try Fixture(["100", "407"])
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss 'GMT'"
            formatter.timeZone = TimeZone(secondsFromGMT: 0)
            let header = absolute ? formatter.string(from: f.time.date.addingTimeInterval(7200)) : "7200"
            let reject = Transport(f.time) { list in
                if !list { throw WeatherImageryTileError.httpRetryAfter(status: 429, value: header) }
            }
            let blocked = await f.refresh(using: .init(store: f.store, transport: reject, clock: f.time.clock()))
            XCTAssertNil(blocked.frame)
            f.time.advance(600, shift: -600)
            let held = await f.refresh(1)
            XCTAssertEqual(held.outcome, .throttled)
            let national = RadarRefreshCoordinator(store: .init(containerURL: f.root), transport: f.transport, clock: f.time.clock())
            let stopped = await national.refresh()
            XCTAssertEqual(stopped.outcome, .throttled)
            XCTAssertEqual(f.transport.count, 0)
            f.time.advance(absolute ? 7800 : 6600)
            let due = await f.refresh(1)
            XCTAssertEqual(due.outcome, .refreshed)
        }
    }

    func testNationwideRetryAtDeadlineHoldsNewTargetAfterBootChange() async throws {
        let f = try Fixture(["100"])
        let reject = Transport(f.time) { _ in
            f.time.advance(12)
            throw WeatherImageryTileError.httpRetryAfter(status: 429, value: "7200")
        }
        let national = RadarRefreshCoordinator(store: .init(containerURL: f.root), transport: reject, clock: f.time.clock())
        let late = await national.refresh()
        XCTAssertEqual(late.outcome, .deadlineExceeded)
        let id = UUID()
        let lease = try XCTUnwrap(f.store.reconcile([id: .saved(regionCode: "407")])[id])
        let clock = f.time.clock(boot: UUID(), trusted: false)
        let new = LocalRadarRefreshCoordinator(store: f.store, transport: f.transport, clock: clock)
        let held = await new.refresh(lease, family: .large, width: 700, height: 730)
        XCTAssertEqual(held.outcome, .throttled)
        XCTAssertEqual(f.transport.count, 0)
        let time = await clock.timelineTime()
        XCTAssertEqual(try RadarServerHold(containerURL: f.root).deadline(at: time), time.effective.addingTimeInterval(3600))
    }
}

extension LocalRadarCacheTests {
    private actor Barrier {
        private var continuation: CheckedContinuation<Void, Never>?
        private var opened = false
        var waiting: Bool { continuation != nil }
        func stop() async {
            if !opened { await withCheckedContinuation { continuation = $0 } }
        }
        func release() {
            opened = true
            continuation?.resume()
            continuation = nil
        }
    }

    private func waitFor(_ predicate: () async -> Bool) async throws {
        for _ in 0..<500 {
            if await predicate() { return }
            try await Task.sleep(nanoseconds: 2_000_000)
        }
        throw RefreshError.deadline
    }

    func testJoinedFamiliesRetainIndependentOwnershipAndCancellation() async throws {
        for cancel in [true, false] {
            let f = try Fixture(["100", "100"])
            let gate = Barrier()
            let net = Transport(f.time) { list in if list { await gate.stop() } }
            let c = LocalRadarRefreshCoordinator(store: f.store, transport: net, clock: f.time.clock())
            let a = Task { await f.refresh(using: c) }
            try await waitFor { await gate.waiting }
            let b = Task { await c.refresh(f.leases[1], family: .large, width: 700, height: 730) }
            try await waitFor { await c.callerCount == 2 }
            if cancel { a.cancel() }
            _ = try f.store.reconcile([f.ids[1]: .saved(regionCode: "100")])
            await gate.release()
            let first = await a.value
            let second = await b.value
            XCTAssertNil(first.frame)
            XCTAssertEqual(second.outcome, .refreshed)
            XCTAssertEqual(second.frame?.viewport.family, .large)
            XCTAssertEqual(net.count, try f.view(1).grid.tiles.count + 1)
        }
    }

    func testLateResponseCannotPublishOrBackOffReaddedConfiguration() async throws {
        for cancel in [true, false] {
            let f = try Fixture(["100"])
            let gate = Barrier()
            let net = Transport(f.time) { list in if list { await gate.stop() } }
            let c = LocalRadarRefreshCoordinator(store: f.store, transport: net, clock: f.time.clock())
            let work = Task { await f.refresh(using: c) }
            try await waitFor { await gate.waiting }
            let source = LocalRadarSource(try f.view(0))
            if cancel { work.cancel() }
            _ = try f.store.reconcile([f.ids[0]: .saved(regionCode: "407")])
            let again = try XCTUnwrap(f.store.reconcile([f.ids[0]: .saved(regionCode: "100")])[f.ids[0]])
            XCTAssertNil(try f.store.acquire(again))
            await gate.release()
            let old = await work.value
            XCTAssertNil(old.frame)
            try await waitFor { (try? f.store.acquire(again)) != nil }
            XCTAssertNil(try f.store.cached(again, source: source, at: f.time.date))
            let successor = await c.refresh(again, family: .medium, width: 676, height: 316)
            XCTAssertEqual(successor.outcome, .refreshed)
        }
    }

    func testAppCatalogInvalidationWhileExtensionSleeps() async throws {
        let f = try Fixture(["100", "407"])
        let seed = await f.refresh()
        XCTAssertNotNil(seed.frame)
        let fence = WeatherPublicationFence(containerURL: f.root)
        let data = try Data(contentsOf: f.catalog)
        try fence.withState { state in
            try fence.invalidate(.init(targets: ["region:100"], catalog: .init(data: nil)), state: &state)
            try fence.replaceCatalog(data)
        }
        XCTAssertNil(f.store.town(f.leases[0]))
        XCTAssertNotNil(f.store.town(f.leases[1]))
        let owner = try XCTUnwrap(f.store.reconcile([f.ids[0]: .saved(regionCode: "100")])[f.ids[0]])
        XCTAssertNotEqual(owner.epoch, f.leases[0].epoch)
        let new = await f.coordinator.refresh(owner, family: .medium, width: 676, height: 316)
        XCTAssertEqual(new.outcome, .refreshed)
    }

    func testServerHoldSurvivesUnavailablePrimaryWriter() async throws {
        let f = try Fixture(["100", "407"])
        let files = WeatherImageryObservationFiles(containerURL: f.root, namespace: "RadarServer-tnn1")
        let hold = RadarServerHold(containerURL: f.root)
        let time = await f.time.clock().timelineTime()
        _ = try hold.deadline(at: time)
        try files.transaction {
            _ = try hold.deadline(at: time, receiving: .init(relative: [(time.instant + 7200, nil)]))
        }
        let other = await f.refresh(1)
        XCTAssertEqual(other.outcome, .throttled)
        XCTAssertEqual(f.transport.count, 0)
    }

    func testCalibrationDuringListCanDisqualifyOldSlot() async throws {
        let f = try Fixture(["100"])
        let first = await f.refresh()
        let timestamp = try XCTUnwrap(first.frame?.observation.observedAtUnixSeconds)
        f.time.advance(1200)
        let net = Transport(f.time) { list in if list { f.time.advance(1, shift: -1260) } }
        let result = await f.refresh(using: .init(store: f.store, transport: net, clock: f.time.clock()))
        XCTAssertEqual(result.frame?.observation.observedAtUnixSeconds, timestamp - 60)
    }
}

extension LocalRadarCacheTests {
    func testCorruptTileAndOverBudgetSourcePreserveLastGood() async throws {
        let f = try Fixture(["100"])
        let first = await f.refresh()
        f.time.advance(1200)
        let broken = Transport(f.time) { list in if !list { throw RadarTileError.invalidImage } }
        let partial = await f.refresh(using: .init(store: f.store, transport: broken, clock: f.time.clock()))
        XCTAssertEqual(partial.outcome, .incompleteObservation)
        XCTAssertEqual(partial.frame?.observation, first.frame?.observation)
        let source = LocalRadarSource(try f.view(0))
        let stride = source.width * 4 + 1
        var rows = Data(count: stride * source.height)
        var seed: UInt32 = 41
        for i in 0..<100_000 where !i.isMultiple(of: stride) {
            seed = seed &* 1_664_525 &+ 1_013_904_223
            rows[i] = UInt8(seed >> 24)
        }
        let png = try RadarPNG.encodeScanlines(rows, width: source.width, height: source.height)
        XCTAssertGreaterThan(png.count, LocalRadarStore.recordLimit)
        let observation = try XCTUnwrap(RadarObservation(observedAtUnixSeconds: Int64(f.time.date.timeIntervalSince1970),
                                                        sourceNode: .tnn1))
        let large = try XCTUnwrap(LocalRadarObservation(source: source, observation: observation, png: png))
        let writer = try XCTUnwrap(f.store.acquire(f.leases[0]))
        XCTAssertThrowsError(try writer.save(large, at: f.time.date, authorizing: [f.ids[0]: f.leases[0]]) { _, _ in
            XCTFail("oversize publication")
        }) { XCTAssertEqual($0 as? WeatherImageryObservationStoreError, .recordTooLarge) }
        XCTAssertEqual(try f.read(0)?.observation, first.frame?.observation)
        XCTAssertLessThanOrEqual((LocalRadarStore.capacity * 2 + 1) * LocalRadarStore.recordLimit
                                  + 3 * RadarObservationStore.maximumRecordBytes, RadarObservationStore.maximumStorageBytes)
    }

    func testCancelledLastSubscriberDuringStagingCannotRename() async throws {
        let f = try Fixture(["100"])
        let staged = expectation(description: "pending observation")
        let release = DispatchSemaphore(value: 0)
        let pending = f.root.appendingPathComponent("Library/Caches/LocalRadarWidget/v1/observation.pending")
        let store = LocalRadarStore(containerURL: f.root, resolver: f.store.resolver) {
            if FileManager.default.fileExists(atPath: pending.path) {
                staged.fulfill()
                _ = release.wait(timeout: .now() + 5)
            }
            return WidgetLocationCatalogStore(containerURL: f.root).load()
        }
        let c = LocalRadarRefreshCoordinator(store: store, transport: f.transport, clock: f.time.clock())
        let work = Task { await f.refresh(using: c) }
        await fulfillment(of: [staged], timeout: 5)
        work.cancel()
        release.signal()
        let result = await work.value
        XCTAssertEqual(result.outcome, .cancelled)
        try await waitFor { (try? f.store.acquire(f.leases[0])) != nil }
        XCTAssertNil(try f.read(0))
    }

    func testLateLocalHeaderBlocksOtherTargetsWithoutPublishing() async throws {
        let f = try Fixture(["100", "407"])
        let late = Transport(f.time) { _ in
            f.time.advance(12)
            throw WeatherImageryTileError.httpRetryAfter(status: 503, value: "7200")
        }
        let result = await f.refresh(using: .init(store: f.store, transport: late, clock: f.time.clock()))
        XCTAssertEqual(result.outcome, .deadlineExceeded)
        XCTAssertNil(try f.read(0))
        let other = await f.refresh(1)
        XCTAssertEqual(other.outcome, .throttled)
        XCTAssertEqual(f.transport.count, 0)
    }
}

extension LocalRadarCacheTests {
    func testMovingToAnotherSlotStillExcludesOldWriter() async throws {
        let f = try Fixture(["100", "407"])
        let index = try XCTUnwrap(f.leases.firstIndex { $0.slot == 1 })
        let gate = Barrier()
        let net = Transport(f.time) { list in if list { await gate.stop() } }
        let c = LocalRadarRefreshCoordinator(store: f.store, transport: net, clock: f.time.clock())
        let task = Task { await f.refresh(index, using: c) }
        try await waitFor { await gate.waiting }
        _ = try f.store.reconcile([:])
        let id = f.ids[index]
        let map = try f.store.reconcile([id: .saved(regionCode: f.leases[index].region)])
        let new = try XCTUnwrap(map[id])
        XCTAssertEqual(new.slot, 0)
        let busy = await c.refresh(new, family: .medium, width: 676, height: 316)
        XCTAssertEqual(busy.outcome, .lockContention)
        await gate.release()
        let old = await task.value
        XCTAssertNil(old.frame)
        XCTAssertEqual(net.count, 1)
        let next = await c.refresh(new, family: .medium, width: 676, height: 316)
        XCTAssertEqual(next.outcome, .refreshed)
    }
}
