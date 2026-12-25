import Foundation
import SwiftUI
import XCTest
import WidgetKit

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

extension LocalRadarCacheTests {
    func testInstalledMultisetAndOutOfOrderConfigurationScans() throws {
        let f = try Fixture(Array(codes.prefix(8)))
        let current = RadarInstallation(identifier: "current-location", family: 1)
        let saved = RadarInstallation(identifier: "region:100", family: 2)
        let duplicate = RadarInstallation.targets([current, saved, saved])
        XCTAssertEqual(duplicate, RadarInstallation.targets([saved, current, saved]))
        XCTAssertEqual(duplicate.count, 3)
        XCTAssertEqual(RadarInstallation.targets(Array(repeating: current, count: 65)).count, 64)
        XCTAssertNil(RadarInstallation(identifier: "region:../", family: 2).identity())
        let first = try f.store.beginInventory()
        let next = try f.store.beginInventory()
        var all = Dictionary(uniqueKeysWithValues: zip(f.ids, f.leases.map { WidgetLocationTarget.saved(regionCode: $0.region) }))
        let key = try XCTUnwrap(current.identity())
        all[key] = .currentLocation
        XCTAssertThrowsError(try f.store.reconcile([:], ticket: first))
        let full = try f.store.reconcile(all, currentAuthorized: true, ticket: next)
        XCTAssertNil(full[key])
        XCTAssertEqual(full.count, 8)
        all.removeValue(forKey: f.ids[5])
        let released = try f.store.reconcile(all, currentAuthorized: true)
        XCTAssertTrue(try XCTUnwrap(released[key]).isCurrent)
        XCTAssertEqual(released[f.ids[0]], f.leases[0])
        XCTAssertThrowsError(try f.store.beginLocation(f.leases[0]))
        XCTAssertNil(f.store.town(try XCTUnwrap(released[key])))
    }

    func testLastRemovalWithoutExtensionAndReinstallationCannotReuseGrants() throws {
        let f = try Fixture(["100"])
        let fence = WeatherPublicationFence(containerURL: f.root)
        let targets: [UUID: WidgetLocationTarget] = [f.ids[0]: .saved(regionCode: "100"), UUID(): .currentLocation]
        let stale = try f.store.beginInventory()
        let latest = try f.store.beginInventory()
        let owners = try f.store.reconcile(targets, currentAuthorized: true, ticket: latest)
        let owner = try XCTUnwrap(owners.values.first { $0.isCurrent })
        _ = try f.store.beginLocation(owner)
        try fence.retireRadarInventory(ifUnchanged: stale)
        XCTAssertNotNil(f.store.town(f.leases[0]))
        try fence.retireRadarInventory(ifUnchanged: latest)
        XCTAssertNil(f.store.town(f.leases[0]))
        XCTAssertThrowsError(try f.store.beginLocation(owner))
        XCTAssertThrowsError(try f.store.reconcile(targets, currentAuthorized: true, ticket: latest))
        let new = try f.store.reconcile(targets, currentAuthorized: true, ticket: f.store.beginInventory())
        XCTAssertNotEqual(new[f.ids[0]], f.leases[0])
        XCTAssertNotEqual(new[owner.configuration], owner)
    }

    func testCatalogFailureDoesNotRetireCurrentOrReassignSavedSlot() throws {
        let f = try Fixture(["100"])
        let fence = WeatherPublicationFence(containerURL: f.root)
        let id = UUID()
        let targets: [UUID: WidgetLocationTarget] = [f.ids[0]: .saved(regionCode: "100"), id: .currentLocation]
        let store = LocalRadarStore(containerURL: f.root, resolver: f.store.resolver, catalog: { nil })
        let token = try store.beginInventory()
        let active = try store.reconcile(targets, currentAuthorized: true, ticket: token)
        XCTAssertEqual(active[f.ids[0]], f.leases.first)
        XCTAssertNil(store.town(f.leases[0]))
        let current = try XCTUnwrap(active[id])
        let first = try store.beginLocation(current)
        let grant = try XCTUnwrap(fence.withState { $0.navigationGrant })
        XCTAssertNotEqual(try store.beginLocation(current), first)
        XCTAssertEqual(try fence.withState { $0.navigationGrant }, grant)
        try fence.retireRadarLocation(ifUnchanged: token)
        XCTAssertNil(try fence.withState { $0.navigationGrant })
        XCTAssertThrowsError(try store.beginLocation(current))
        XCTAssertNotNil(f.store.town(f.leases[0]))
    }

    private func current(_ f: Fixture, ids: [UUID]) throws -> ([Lease], RadarPosition, RadarFix) {
        let targets = Dictionary(uniqueKeysWithValues: ids.map { ($0, WidgetLocationTarget.currentLocation) })
        let active = try f.store.reconcile(targets, currentAuthorized: true)
        let owners = try ids.map { try XCTUnwrap(active[$0]) }
        let token = try f.store.beginLocation(owners[0])
        let point = try XCTUnwrap(RadarCenter(longitude: 121.51, latitude: 25.03))
        let position = RadarPosition.gps(point)
        let view = try XCTUnwrap(position.viewport(.medium, width: 676, height: 316))
        return (owners, position, RadarFix(token: token, source: .init(view), allowed: { true }))
    }

    func testPrivateAcquisitionSurvivesJoiningFamilyAndRemovalOfInitiator() async throws {
        let f = try Fixture(["100"])
        let ids = [UUID(), UUID()]
        let (leases, position, fix) = try current(f, ids: ids)
        let barrier = Barrier()
        let transport = Transport(f.time) { list in if list { await barrier.stop() } }
        let c = LocalRadarRefreshCoordinator(store: f.store, transport: transport, clock: f.time.clock())
        let a = Task { await c.refresh(leases[0], family: .medium, width: 676, height: 316, position: position, fix: fix) }
        try await waitFor { await barrier.waiting }
        let b = Task { await c.refresh(leases[1], family: .large, width: 700, height: 730, position: position, fix: fix) }
        try await waitFor { await c.callerCount == 2 }
        _ = try f.store.reconcile([ids[1]: .currentLocation], currentAuthorized: true)
        await barrier.release()
        let first = await a.value
        let second = await b.value
        XCTAssertNil(first.frame)
        XCTAssertEqual(second.frame?.viewport.family, .large)
        XCTAssertEqual(transport.count, 1 + (second.frame?.viewport.grid.tiles.count ?? 0))
        let file = f.store.files(leases[1].slot).slots[0]
        let bytes = try Data(contentsOf: file)
        XCTAssertNil(bytes.range(of: Data("121.51".utf8)))
        XCTAssertNil(bytes.range(of: Data("25.03".utf8)))
        let reconstructed = LocalRadarStore(containerURL: f.root, resolver: f.store.resolver)
        XCTAssertNotNil(try reconstructed.cached(leases[1], source: fix.source, at: f.time.date, fix: fix))
        let fence = WeatherPublicationFence(containerURL: f.root)
        try fence.updateRadarAuthorization(allowed: true, precise: true)
        try fence.updateRadarAuthorization(allowed: true, precise: false)
        try fence.updateRadarAuthorization(allowed: true, precise: true)
        XCTAssertFalse(reconstructed.authorized(leases[1], fix: fix))
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
    }

    func testRevocationBeforeFixDuringListTilesAndAtPublication() async throws {
        for phase in 0...3 {
            let f = try Fixture(["100"])
            let (leases, position, fix) = try current(f, ids: [UUID()])
            let owner = leases[0]
            let transport = Transport(f.time) { list in
                if (phase == 1 && list) || (phase == 2 && !list) { try f.store.revokeCurrent() }
            }
            if phase == 0 { try f.store.revokeCurrent() }
            let c = LocalRadarRefreshCoordinator(store: f.store, transport: transport, clock: f.time.clock()) {
                if phase == 3 { try f.store.revokeCurrent() }
            }
            let result = await c.refresh(owner, family: .medium, width: 676, height: 316, position: position, fix: fix)
            XCTAssertNil(result.frame)
            XCTAssertFalse(f.store.authorized(owner, fix: fix))
            XCTAssertTrue(f.store.files(owner.slot).slots.allSatisfy { !FileManager.default.fileExists(atPath: $0.path) })
            if phase == 0 { XCTAssertEqual(transport.count, 0) }
            if phase == 1 { XCTAssertEqual(transport.count, 1) }
        }
    }

    func testLocationABAInterruptedStagingAndSharedDeadline() async throws {
        let f = try Fixture(["100"])
        let (leases, position, fix) = try current(f, ids: [UUID()])
        let owner = leases[0]
        _ = try f.store.beginLocation(owner)
        let last = try f.store.beginLocation(owner)
        XCTAssertFalse(f.store.authorized(owner, fix: fix))
        let current = RadarFix(token: last, source: fix.source, allowed: { true })
        let transport = Transport(f.time) { _ in f.time.advance(2) }
        let c = LocalRadarRefreshCoordinator(store: f.store, transport: transport, clock: f.time.clock())
        let result = await c.refresh(owner, family: .medium, width: 676, height: 316, position: position,
                                     fix: current, operationDeadline: f.time.clock().instant() + 1)
        XCTAssertNil(result.frame)
        XCTAssertEqual(transport.count, 1)
        let pending = f.root.appendingPathComponent("Library/Caches/LocalRadarWidget/v1/observation.pending")
        try FileManager.default.createDirectory(at: pending.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("interrupted".utf8).write(to: pending)
        try f.store.revokeCurrent()
        XCTAssertFalse(FileManager.default.fileExists(atPath: pending.path))
    }

    @available(iOS 17.0, *)
    @MainActor func testSmallRadarCaptionFitsTheNarrowTextColumnWithoutVerticalCompression() throws {
        let base = try XCTUnwrap(Bundle.main.builtInPlugInsURL)
        let bundle = try XCTUnwrap(Bundle(url: base.appendingPathComponent("DPIPWidgetsExtension.appex")))
        // 141 pt minus two 16 pt margins. Leave height unconstrained to
        // catch a layout that would only fit by truncating its last row.
        let column: CGFloat = 109
        for lang in ["zh-Hant", "en", "ja"] {
            let copy = RadarWidgetCopy(locale: Locale(identifier: lang), resourceBundle: bundle)
            let state = ["offline", "earlier", "none"].map { copy.localized($0) }.joined(separator: " · ")
            for (name, source, symbol, status, stamp) in [
                ("中正區", "", nil, state, "12/31 23:59"),
                ("", copy.localized("current"), nil, copy.localized("revoked"), ""),
                ("", copy.localized("current"), nil, copy.localized("needsAuthorization"), ""),
                ("", copy.localized("current"), nil, copy.localized("location"), ""),
                (copy.localized("current"), "", "location.fill", state, "12/31 23:59"),
                ("太麻里鄉", copy.localized("area"), nil, state, "12/31 23:59"),
                (copy.localized("title"), "", nil, copy.localized("missing"), "")
            ] {
                let caption = ImageryWidgetCaption(
                    family: .systemSmall, title: name, source: source, symbol: symbol,
                    state: status, stamp: stamp, lightInk: true
                )
                    .environment(\.locale, Locale(identifier: lang))
                    .environment(\.dynamicTypeSize, .accessibility5)
                let renderer = ImageRenderer(content: caption)
                renderer.proposedSize = ProposedViewSize(width: column, height: nil)
                let image = try XCTUnwrap(renderer.uiImage)
                XCTAssertLessThanOrEqual(image.size.width, column, "\(lang) \(source)")
                XCTAssertLessThanOrEqual(image.size.height, column, "\(lang) \(source) \(status)")
                XCTAssertGreaterThan(image.size.height, 20)
            }
        }
    }

    @available(iOS 17.0, *)
    @MainActor func testSmallRadarUsesOneRowWhenItFitsAndWrapsWithoutShrinking() throws {
        func height(_ title: String, _ stamp: String, _ width: CGFloat) throws -> CGFloat {
            let view = ImageryWidgetCaption(family: .systemSmall, title: title, state: "", stamp: stamp, lightInk: false)
                .environment(\.dynamicTypeSize, .large)
            let renderer = ImageRenderer(content: view)
            renderer.proposedSize = ProposedViewSize(width: width, height: nil)
            return try XCTUnwrap(renderer.uiImage).size.height
        }
        for title in ["雷達回波", "Radar", "雨雲レーダー"] {
            let single = try height(title, "", 130)
            XCTAssertEqual(try height(title, "23:50", 130), single, accuracy: 2)
            XCTAssertGreaterThan(try height(title, "12/31 23:50", 109), single + 8)
        }
    }

    @available(iOS 17.0, *)
    @MainActor func testLocalRadarStatusAndTimeFitAtTheAccessibilityLimit() throws {
        let base = try XCTUnwrap(Bundle.main.builtInPlugInsURL)
        let bundle = try XCTUnwrap(Bundle(url: base.appendingPathComponent("DPIPWidgetsExtension.appex")))
        let directory = try WidgetTownshipResourceLoader().load(bundle: bundle).directory
        let town = try XCTUnwrap(directory.township(regionCode: "407"))
        let obs = try XCTUnwrap(RadarObservation(observedAtUnixSeconds: 1_797_724_800, sourceNode: .tnn1))
        let view = try XCTUnwrap(LocalRadarViewport(township: town, fallback: true, family: .medium, width: 640, height: 320))
        let frame = LocalRadarFrame(observation: obs, viewport: view, png: Data(), hasVisibleEchoes: false)
        let entry = LocalRadarEntry(date: obs.observedAt.addingTimeInterval(2100), target: .currentLocation,
                                    place: "臺中市西屯區", frame: frame, state: .stale, offline: true)
        for language in ["zh-Hant", "en", "ja"] {
            let copy = RadarWidgetCopy(locale: Locale(identifier: language), resourceBundle: bundle)
            let text = copy.localInformation(entry, rendered: true, directory: directory)
            let combined = ["offline", "earlier", "none"].map { copy.localized($0) }.joined(separator: " · ")
            XCTAssertEqual(text.state, combined)
            XCTAssertEqual(text.visibleSource, copy.localized("area"))
            XCTAssertNil(text.symbol)
            XCTAssertEqual(text.place, "西屯區")
            XCTAssertEqual(text.stamp, "12/20 08:00")
            XCTAssertTrue(text.spoken.contains("臺中市西屯區"))
            XCTAssertTrue(text.spoken.contains(combined))
            let revoked = LocalRadarEntry(date: .now, target: .currentLocation, state: .revoked)
            let prompt = copy.localInformation(revoked, rendered: false, directory: directory)
            XCTAssertFalse(prompt.spoken.contains(text.place))
            XCTAssertTrue(prompt.stamp.isEmpty)
            let center = try XCTUnwrap(RadarCenter(longitude: town.longitude, latitude: town.latitude))
            let gps = try XCTUnwrap(LocalRadarViewport(gps: center, family: .medium, width: 640, height: 320))
            let unnamed = LocalRadarFrame(observation: obs, viewport: gps, png: Data(), hasVisibleEchoes: false)
            let current = LocalRadarEntry(date: entry.date, target: .currentLocation, frame: unnamed,
                                          state: .stale, offline: true)
            let location = copy.localInformation(current, rendered: true, directory: directory)
            XCTAssertEqual(location.place, copy.localized("current"))
            XCTAssertEqual(location.symbol, WidgetLocationStyle.currentSymbol)
            XCTAssertEqual(location.state, combined)
            for info in [text, prompt, location] {
                let caption = ImageryWidgetCaption(
                    family: .systemMedium, title: info.place, source: info.visibleSource,
                    symbol: info.symbol, state: info.state, stamp: info.stamp, lightInk: true
                )
                XCTAssertEqual(caption.secondary, info.visibleSource.isEmpty || info.place.isEmpty
                    ? info.state : copy.localized("area") + " · " + combined)
                for type in [DynamicTypeSize.accessibility1, .accessibility5] {
                    let scaled = caption.environment(\.locale, copy.locale).environment(\.dynamicTypeSize, type)
                    let renderer = ImageRenderer(content: scaled)
                    renderer.proposedSize = ProposedViewSize(width: 260, height: nil)
                    let size = try XCTUnwrap(renderer.uiImage).size
                    XCTAssertLessThanOrEqual(size.width, 260, language)
                    XCTAssertLessThanOrEqual(size.height, 109, "\(language) \(info.place) \(info.state) \(type)")
                }
            }
        }
    }

    func testSmallRadarShortensDuplicateTownshipsAndPreservesSpokenNames() throws {
        let fixture = try Fixture(["100"])
        let directory = fixture.store.resolver.directory
        let groups = Dictionary(grouping: directory.townships, by: { $0.displayName })
        XCTAssertEqual(directory.townships.count, 368)
        XCTAssertEqual(groups.values.filter { $0.count > 1 }.count, 8)
        for town in directory.townships {
            let name = town.administrativeAreaName + town.displayName
            XCTAssertEqual(directory.compactRadarName(name), town.displayName)
        }
        XCTAssertEqual(directory.compactRadarName(""), "")
        XCTAssertEqual(directory.compactRadarName("Unknown"), "Unknown")
        let base = try XCTUnwrap(Bundle.main.builtInPlugInsURL)
        let bundle = try XCTUnwrap(Bundle(url: base.appendingPathComponent("DPIPWidgetsExtension.appex")))
        for lang in ["zh-Hant", "en", "ja"] {
            let copy = RadarWidgetCopy(locale: Locale(identifier: lang), resourceBundle: bundle)
            let entry = LocalRadarEntry(date: fixture.time.date, target: .saved(regionCode: "407"),
                                        place: "臺中市西屯區", state: .capacity)
            let text = copy.localInformation(entry, rendered: true, small: true, directory: directory)
            XCTAssertEqual(text.place, "西屯區")
            XCTAssertNil(text.symbol)
            XCTAssertTrue(text.visibleSource.isEmpty)
            XCTAssertTrue(text.spoken.hasPrefix(entry.place))
            XCTAssertTrue(text.spoken.contains(copy.localized("saved")))
            XCTAssertEqual(copy.localInformation(entry, rendered: true).place, entry.place)
            XCTAssertEqual(copy.localInformation(entry, rendered: true, small: true).place, entry.place)
            for state: RadarAvailability in [.expired, .revoked, .needsAuthorization, .location, .capacity, .invalid, .offline, .incomplete] {
                let missing = LocalRadarEntry(date: fixture.time.date, target: .currentLocation, state: state)
                let info = copy.localInformation(missing, rendered: false, small: true, directory: directory)
                XCTAssertEqual(info.state, copy.localized(state.rawValue))
                XCTAssertTrue(info.spoken.contains(info.state))
                XCTAssertFalse(info.state.hasPrefix("radar."))
                XCTAssertEqual(info.spoken.components(separatedBy: "DPIP").count, 2)
                XCTAssertTrue(info.stamp.isEmpty && info.place.isEmpty)
            }
        }
    }

    func testSmallLocalMidnightRetainsIdentityAndStopsAtLocationExpiry() throws {
        let f = try Fixture(["100"])
        let directory = f.store.resolver.directory
        let town = try XCTUnwrap(directory.township(regionCode: "100"))
        let point = try XCTUnwrap(RadarCenter(longitude: town.longitude, latitude: town.latitude))
        let base = try XCTUnwrap(Bundle.main.builtInPlugInsURL)
        let bundle = try XCTUnwrap(Bundle(url: base.appendingPathComponent("DPIPWidgetsExtension.appex")))
        // 23:50 in Taipei, with the device clock one hour fast.
        let obs = try XCTUnwrap(RadarObservation(observedAtUnixSeconds: 1_798_732_200, sourceNode: .tnn1))
        let device = obs.observedAt.addingTimeInterval(3600)
        let time = WeatherImageryTime(effective: obs.observedAt, device: device, instant: 1, boot: nil, trusted: true)
        for source in ["saved", "gps", "area"] {
            let view = try XCTUnwrap(source == "gps"
                ? LocalRadarViewport(gps: point, family: .small, width: 316, height: 316)
                : LocalRadarViewport(township: town, fallback: source == "area", family: .small, width: 316, height: 316))
            let frame = LocalRadarFrame(observation: obs, viewport: view, png: Data(), hasVisibleEchoes: false)
            let saved = source == "saved"
            let target: WidgetLocationTarget = saved ? .saved(regionCode: "100") : .currentLocation
            let plan = LocalRadarEntry.plan(target: target, place: "臺北市中正區", frame: frame, failure: .offline,
                                             time: time, locationExpiry: saved ? nil : device.addingTimeInterval(600))
            XCTAssertEqual(plan.entries.map(\.state), saved ? [.empty, .empty, .stale, .expired] : [.empty, .location])
            XCTAssertEqual(plan.entries.map { $0.date.timeIntervalSince(device) },
                           saved ? [0, 600, 1800, 3600] : [0, 600])
            XCTAssertEqual(plan.policy, .after(device.addingTimeInterval(saved ? 1200 : 600)))
            XCTAssertNil(plan.entries.last?.frame)
            XCTAssertEqual(plan.entries.last?.place, saved ? "臺北市中正區" : "")
            for lang in ["zh-Hant", "en", "ja"] {
                let copy = RadarWidgetCopy(locale: Locale(identifier: lang), resourceBundle: bundle)
                let first = try XCTUnwrap(plan.entries.first)
                let info = copy.localInformation(first, rendered: true, small: true, directory: directory)
                XCTAssertEqual(info.place, "中正區")
                XCTAssertEqual(info.stamp, "23:50")
                XCTAssertEqual(info.symbol, source == "gps" ? "location.fill" : nil)
                XCTAssertEqual(info.source, copy.localized(source))
                XCTAssertTrue(info.spoken.contains("臺北市中正區"))
                let spokenSource = copy.localized(source == "area" ? "townshipSource" : source)
                XCTAssertFalse(spokenSource.hasPrefix("radar."))
                XCTAssertTrue(info.spoken.contains(spokenSource))
                if source == "area" { XCTAssertFalse(info.spoken.contains("GPS")) }
                XCTAssertTrue(info.spoken.contains(copy.time(obs.observedAt, spoken: true)))
                if saved {
                    for entry in plan.entries.dropFirst().dropLast() {
                        let text = copy.localInformation(entry, rendered: true, small: true, directory: directory)
                        XCTAssertEqual(text.stamp, "12/31 23:50")
                        XCTAssertEqual(entry.url, first.url)
                        XCTAssertTrue(text.state.contains(copy.localized("offline")))
                        XCTAssertTrue(text.state.contains(copy.localized("none")))
                        XCTAssertEqual(text.state.contains(copy.localized("earlier")), entry.state == .stale)
                    }
                } else if source == "gps" {
                    var unnamed = first
                    unnamed.place = ""
                    let text = copy.localInformation(unnamed, rendered: true, small: true, directory: directory)
                    XCTAssertEqual(text.place, copy.localized("current"))
                    XCTAssertFalse(text.spoken.contains("中正區"))
                }
            }
        }
    }

    @available(iOS 17.0, *)
    @MainActor func testGalleryIsAnOfflineIllustrationWithoutObservationOrTarget() throws {
        let base = try XCTUnwrap(Bundle.main.builtInPlugInsURL)
        let bundle = try XCTUnwrap(Bundle(url: base.appendingPathComponent("DPIPWidgetsExtension.appex")))
        let directory = try WidgetTownshipResourceLoader().load(bundle: bundle).directory
        for (family, width, height) in [(WidgetFamily.systemSmall, 162, 162), (.systemMedium, 342, 162),
                                         (.systemLarge, 342, 358)] {
            let entry = LocalRadarProvider.sample(family: family, size: CGSize(width: width, height: height))
            XCTAssertEqual(entry.state, .preview)
            XCTAssertNil(entry.frame)
            XCTAssertNil(entry.gpsTownCode)
            XCTAssertNil(entry.url)
            XCTAssertNil(entry.target.sourceIdentifier)
            XCTAssertTrue(RadarInstallation.targets([.init(identifier: "", family: family.rawValue)]).isEmpty)
            let view = LocalRadarView(entry: entry, bundle: bundle, familyOverride: family)
            XCTAssertFalse(view.usesTextOnly(at: .accessibility5))
            let installed = LocalRadarEntry(date: .now, target: .currentLocation, state: .pending)
            let live = LocalRadarView(entry: installed, bundle: bundle, familyOverride: family)
            XCTAssertEqual(live.usesTextOnly(at: .accessibility5), family != .systemSmall)
            XCTAssertFalse(live.usesTextOnly(at: .large))
            let map = try XCTUnwrap(view.map(scheme: .light))
            let dark = try XCTUnwrap(view.map(scheme: .dark))
            let lightPixels = try XCTUnwrap(map.dataProvider?.data as Data?)
            let darkPixels = try XCTUnwrap(dark.dataProvider?.data as Data?)
            XCTAssertNotEqual(lightPixels, darkPixels)
            XCTAssertEqual(map.width, width * 2)
            XCTAssertEqual(map.height, height * 2)
            for lang in ["zh-Hant", "en", "ja"] {
                let copy = RadarWidgetCopy(locale: Locale(identifier: lang), resourceBundle: bundle)
                let text = copy.localInformation(entry, rendered: true, small: family == .systemSmall, directory: directory)
                XCTAssertEqual(text.place, "西屯區")
                XCTAssertEqual(text.state, copy.localized("sample"))
                XCTAssertFalse(text.state.hasPrefix("radar."))
                XCTAssertTrue(text.spoken.contains(copy.localized("preview")))
                XCTAssertFalse(text.spoken.contains(copy.localized("fresh")))
                XCTAssertFalse(text.spoken.contains(copy.localized("choose")))
            }
        }
    }

    func testGalleryUsesOneDiscreteSourceAndRejectsInvalidRasters() throws {
        let base = try XCTUnwrap(Bundle.main.builtInPlugInsURL)
        let bundle = try XCTUnwrap(Bundle(url: base.appendingPathComponent("DPIPWidgetsExtension.appex")))
        let directory = try WidgetTownshipResourceLoader().load(bundle: bundle).directory
        let town = try XCTUnwrap(directory.township(regionCode: LocalRadarGallery.regionCode))
        let medium = try XCTUnwrap(LocalRadarViewport(township: town, fallback: false, family: .medium,
                                                     width: 684, height: 324))
        let source = LocalRadarSource(medium)
        let png = try LocalRadarGallery.sourcePNG(source)
        XCTAssertEqual(try LocalRadarGallery.sourcePNG(source), png)
        for (family, width, height) in [(LocalRadarViewport.Family.small, 324, 324),
                                         (.medium, 684, 324), (.large, 684, 716)] {
            let view = try XCTUnwrap(LocalRadarViewport(township: town, fallback: false, family: family,
                                                       width: width, height: height))
            XCTAssertEqual(LocalRadarSource(view), source)
            XCTAssertThrowsError(try LocalRadarObservation.crop(Data(), source: source, for: view))
            XCTAssertThrowsError(try LocalRadarObservation.crop(png.dropLast(), source: source, for: view))
            let crop = try LocalRadarObservation.crop(png, source: source, for: view)
            XCTAssertTrue(crop.visible)
            let bytes = try XCTUnwrap(RadarPNG.decode(crop.png, width: width, height: height))
            var colors = Set<UInt32>()
            bytes.withUnsafeBytes { (pixels: UnsafeRawBufferPointer) in
                for offset in stride(from: 0, to: pixels.count, by: 4) {
                    colors.insert(pixels.loadUnaligned(fromByteOffset: offset, as: UInt32.self).bigEndian)
                }
            }
            XCTAssertTrue(colors.contains(0))
            XCTAssertTrue(colors.contains(0x00A3FFFF))
            XCTAssertTrue(colors.contains(0x00D300FF))
            XCTAssertTrue(colors.allSatisfy { $0 == 0 || $0 & 255 == 255 })
        }
    }

    func testRemovingSavedAreaDuringRefreshClearsTheRecoveryCaptionAndSpeech() throws {
        let base = try XCTUnwrap(Bundle.main.builtInPlugInsURL)
        let bundle = try XCTUnwrap(Bundle(url: base.appendingPathComponent("DPIPWidgetsExtension.appex")))
        let time = WeatherImageryTime(effective: .now, device: .now, instant: 1, boot: nil, trusted: true)
        let plan = LocalRadarEntry.plan(target: .saved(regionCode: "407"), place: "臺中市西屯區",
                                        frame: nil, failure: .invalid, time: time)
        let entry = try XCTUnwrap(plan.entries.first)
        XCTAssertEqual(entry.state, .invalid)
        XCTAssertTrue(entry.place.isEmpty)
        XCTAssertNil(entry.frame)
        for language in ["zh-Hant", "en", "ja"] {
            let copy = RadarWidgetCopy(locale: Locale(identifier: language), resourceBundle: bundle)
            let text = copy.localInformation(entry, rendered: false)
            XCTAssertEqual(text.state, copy.localized("invalid"))
            XCTAssertTrue(text.place.isEmpty && text.stamp.isEmpty)
            XCTAssertFalse(text.spoken.contains("西屯區"))
        }
    }

    func testUnavailableTimelineCannotDisplayGallerySample() {
        let time = WeatherImageryTime(effective: .now, device: .now, instant: 1, boot: nil, trusted: true)
        for state in [RadarAvailability.pending, .needsAuthorization, .revoked, .offline, .invalid, .location,
                      .incomplete, .capacity, .outside, .expired] {
            let plan = LocalRadarEntry.plan(target: .currentLocation, place: "Private town", frame: nil,
                                            failure: state, time: time)
            XCTAssertEqual(plan.entries.count, 1)
            XCTAssertEqual(plan.entries.first?.state, state)
            XCTAssertNil(plan.entries.first?.frame)
            XCTAssertNil(plan.entries.first?.previewSize)
            XCTAssertNil(plan.entries.first?.gpsTownCode)
            XCTAssertEqual(plan.entries.first?.place, "")
        }
    }

    @available(iOS 17.0, *)
    func testNewIntentDefaultsWithoutReinterpretingExplicitChoices() async throws {
        let suggested = await RadarPlaceOptions().defaultResult()
        XCTAssertEqual(suggested, "current-location")
        let intent = LocalRadarIntent()
        XCTAssertEqual(intent.place, suggested)
        for choice in ["region:100", "region:202", "current-location", "region:bad", "", nil] {
            intent.place = choice
            XCTAssertEqual(intent.place, choice)
            let id = RadarInstallation(identifier: intent.place ?? "", family: WidgetFamily.systemSmall.rawValue)
            if choice == nil || choice == "" || choice == "region:bad" {
                XCTAssertNil(id.identity())
            } else {
                XCTAssertNotNil(id.identity())
                XCTAssertEqual(WidgetLocationTarget(identifier: id.identifier).sourceIdentifier, choice)
            }
        }
        XCTAssertEqual(RadarPermission.recovery(for: .notDetermined), .needsAuthorization)
        for status: WidgetLocationAuthorization in [.denied, .restricted, .authorizedWhenInUse, .authorizedAlways] {
            XCTAssertEqual(RadarPermission.recovery(for: status), .revoked)
        }
    }

    func testGPSOverlayMatchesExactSavedGeometryAndUnresolvedPointDiffers() throws {
        let resolver = try WidgetTownshipResourceLoader().load(bundle: Bundle(for: Self.self))
        let geo = try LocalRadarGeography.load(bundle: Bundle(for: Self.self))
        let town = try XCTUnwrap(resolver.directory.township(regionCode: "407"))
        let center = try XCTUnwrap(RadarCenter(longitude: town.longitude, latitude: town.latitude))
        let verified = try XCTUnwrap(RadarPosition.containingTown(center, accuracy: 50, resolver: resolver, geography: geo))
        let width = 676, height = 316
        func pixels(_ view: LocalRadarViewport, code: String? = nil) throws -> Data {
            let map = try LocalRadarBasemap(viewport: view, resolver: resolver, geography: geo, gpsTownCode: code)
            let context = try XCTUnwrap(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            map.drawBoundaries(in: context, palette: .light, scale: 2)
            return Data(bytes: try XCTUnwrap(context.data), count: height * context.bytesPerRow)
        }
        let saved = try XCTUnwrap(LocalRadarViewport(township: town, fallback: false, family: .medium,
                                                    width: width, height: height))
        let area = try XCTUnwrap(LocalRadarViewport(township: town, fallback: true, family: .medium,
                                                   width: width, height: height))
        let gps = try XCTUnwrap(LocalRadarViewport(gps: center, family: .medium, width: width, height: height))
        let outline = try pixels(gps, code: verified.regionCode)
        XCTAssertEqual(outline, try pixels(saved))
        XCTAssertNotEqual(outline, try pixels(area))
        let point = try pixels(gps)
        XCTAssertNotEqual(outline, point)
        XCTAssertEqual(point, try pixels(gps, code: "100"))
        let edge = try XCTUnwrap(resolver.boundaries.shape(regionCode: "407")?.polygons.first?.rings.first?.first)
        let border = try XCTUnwrap(RadarCenter(longitude: edge.longitude, latitude: edge.latitude))
        XCTAssertNil(RadarPosition.containingTown(border, accuracy: 50, resolver: resolver, geography: geo))
    }

    func testAllFamiliesKeepGPSCenterAndHighlightOnlyVerifiedTownships() throws {
        let f = try Fixture(["407"])
        let resolver = f.store.resolver
        let geo = try LocalRadarGeography.load(bundle: Bundle(for: Self.self))
        let fix = try XCTUnwrap(RadarCenter(longitude: 120.6403, latitude: 24.176))
        let town = try XCTUnwrap(RadarPosition.containingTown(fix, accuracy: 100, resolver: resolver, geography: geo))
        XCTAssertEqual(town.regionCode, "407")
        XCTAssertNotEqual(fix.longitude, town.longitude)
        let obs = try XCTUnwrap(RadarObservation(observedAtUnixSeconds: 1_796_638_801, sourceNode: .tnn1))
        let time = WeatherImageryTime(effective: obs.observedAt, device: obs.observedAt, instant: 1, boot: nil, trusted: true)
        let base = try XCTUnwrap(Bundle.main.builtInPlugInsURL)
        let bundle = try XCTUnwrap(Bundle(url: base.appendingPathComponent("DPIPWidgetsExtension.appex")))
        for family in LocalRadarViewport.Family.allCases {
            let width = family == .small ? 316 : 676
            let height = family == .large ? 708 : 316
            let gps = try XCTUnwrap(LocalRadarViewport(gps: fix, family: family, width: width, height: height))
            let map = try LocalRadarBasemap(viewport: gps, resolver: resolver, geography: geo, gpsTownCode: town.regionCode)
            XCTAssertEqual(map.selectedCode, "407")
            XCTAssertEqual(map.viewport.center, fix)
            XCTAssertEqual(map.viewport.source, .gps)
            for missing in [nil, "100"] {
                let point = try LocalRadarBasemap(viewport: gps, resolver: resolver, geography: geo, gpsTownCode: missing)
                XCTAssertNil(point.selectedCode)
                XCTAssertEqual(point.viewport, gps)
            }
            for source in ["saved", "gps", "area", "unresolved"] {
                let saved = source == "saved"
                let view = try XCTUnwrap(saved || source == "area"
                    ? LocalRadarViewport(township: town, fallback: !saved, family: family, width: width, height: height)
                    : gps)
                let frame = LocalRadarFrame(observation: obs, viewport: view, png: Data(), hasVisibleEchoes: true)
                let name = source == "unresolved" ? "" : "臺中市西屯區"
                let plan = LocalRadarEntry.plan(target: saved ? .saved(regionCode: "407") : .currentLocation,
                    place: name, frame: frame, failure: .incomplete, time: time,
                    locationExpiry: saved ? nil : time.device.addingTimeInterval(600),
                    gpsTownCode: source == "gps" ? "407" : nil)
                let entry = try XCTUnwrap(plan.entries.first)
                XCTAssertNil(plan.entries.last?.gpsTownCode)
                XCTAssertNil(entry.previewSize)
                XCTAssertEqual(entry.gpsTownCode, source == "gps" ? "407" : nil)
                XCTAssertEqual(entry.url?.absoluteString,
                               "dpip:///map?layer=radar&widgetLocation=" + (saved ? "region%3A407" : "current-location"))
                for lang in ["zh-Hant", "en", "ja"] {
                    let copy = RadarWidgetCopy(locale: Locale(identifier: lang), resourceBundle: bundle)
                    let info = copy.localInformation(entry, rendered: true, small: family == .small, directory: resolver.directory)
                    XCTAssertEqual(info.place, name.isEmpty ? copy.localized("current") : "西屯區")
                    XCTAssertEqual(info.symbol, view.source == .gps ? "location.fill" : nil)
                    XCTAssertEqual(info.visibleSource, source == "area" ? copy.localized("area") : "")
                    XCTAssertEqual(info.spoken.contains("臺中市西屯區"), !name.isEmpty)
                    if source == "area" {
                        let broken = copy.localInformation(entry, rendered: false, directory: resolver.directory)
                        XCTAssertNil(broken.symbol)
                        XCTAssertTrue(broken.stamp.isEmpty)
                        XCTAssertEqual(broken.state, copy.localized("incomplete"))
                        XCTAssertTrue(broken.spoken.contains(copy.localized("townshipSource")))
                        XCTAssertEqual(broken.visibleSource, copy.localized("area"))
                    }
                }
            }
        }
    }

    func testRadarLocationAccuracyRequestAgeAndUnsupportedCoordinates() throws {
        let f = try Fixture(["100"])
        let geo = try LocalRadarGeography.load(bundle: Bundle(for: Self.self))
        let now = f.time.date
        func qualify(_ meters: Double, precise: Bool = true, age: Double = 0,
                     lon: Double = 120.6403, lat: Double = 24.176) -> RadarPosition? {
            RadarPosition.qualify(.init(latitude: lat, longitude: lon, timestamp: now.addingTimeInterval(-age),
                                        horizontalAccuracy: meters, precise: precise),
                                  now: now, started: now, resolver: f.store.resolver, geography: geo)
        }
        guard case .gps(let point) = qualify(625) else { return XCTFail("qualified point missing") }
        let town = RadarPosition.containingTown(point, accuracy: 100, resolver: f.store.resolver, geography: geo)
        XCTAssertEqual(town?.regionCode, "407")
        let sea = try XCTUnwrap(RadarCenter(longitude: 120, latitude: 24))
        XCTAssertNil(RadarPosition.containingTown(sea, accuracy: 100, resolver: f.store.resolver, geography: geo))
        guard case .township = qualify(100, precise: false) else { return XCTFail("area fallback missing") }
        for value in [-1.0, .nan, .infinity, 2501] { XCTAssertNil(qualify(value)) }
        XCTAssertNil(qualify(10, age: -1))
        XCTAssertNil(qualify(10, age: 2))
        XCTAssertNil(qualify(100, precise: false, lon: 120, lat: 24))
        XCTAssertNil(qualify(100, precise: false, lon: 139.7, lat: 35.7))
        XCTAssertFalse(try XCTUnwrap(qualify(10, lon: 139.7, lat: 35.7)?
            .viewport(.medium, width: 676, height: 316)).supported)
    }

    func testTransitionsLocationExpiryLinksAndLocalizedStates() async throws {
        let f = try Fixture(["100"])
        let result = await f.refresh()
        let frame = try XCTUnwrap(result.frame)
        let time = await f.time.clock().timelineTime()
        let saved = LocalRadarEntry.plan(target: .saved(regionCode: "100"), place: "臺北市中正區",
                                         frame: frame, failure: .offline, time: time)
        XCTAssertEqual(saved.entries.map(\.state), [.fresh, .stale, .expired])
        XCTAssertEqual(saved.entries.map { $0.date.timeIntervalSince(time.device) }, [0, 1800, 3600])
        XCTAssertNil(saved.entries.last?.frame)
        XCTAssertEqual(saved.entries[0].url?.absoluteString, "dpip:///map?layer=radar&widgetLocation=region%3A100")
        let current = LocalRadarEntry.plan(target: .currentLocation, place: "Private town", frame: frame,
                                           failure: .offline, time: time, locationExpiry: time.device.addingTimeInterval(600))
        let offline = LocalRadarEntry.plan(target: .currentLocation, place: "Private town", frame: nil,
                                            failure: .offline, time: time)
        XCTAssertEqual(offline.entries.first?.place, "")
        XCTAssertEqual(current.entries.map(\.state), [.fresh, .location])
        XCTAssertNil(current.entries.last?.frame)
        XCTAssertEqual(current.entries.last?.place, "")
        XCTAssertEqual(current.entries[0].url?.absoluteString, "dpip:///map?layer=radar&widgetLocation=current-location")
        let base = try XCTUnwrap(Bundle.main.builtInPlugInsURL)
        let bundle = try XCTUnwrap(Bundle(url: base.appendingPathComponent("DPIPWidgetsExtension.appex")))
        for lang in ["en", "ja", "zh-Hant"] {
            let copy = RadarWidgetCopy(locale: Locale(identifier: lang), resourceBundle: bundle)
            let speech = copy.localInformation(saved.entries[0], rendered: true).spoken
            XCTAssertTrue(speech.hasPrefix("臺北市中正區"))
            let small = copy.localInformation(saved.entries[0], rendered: true, small: true)
            XCTAssertEqual(small.spoken, speech + ". DPIP")
            XCTAssertEqual(small.place, "臺北市中正區")
            XCTAssertEqual(small.stamp, "18:20")
            XCTAssertEqual(copy.localInformation(saved.entries[0], rendered: true).stamp,
                           copy.compactTime(frame.observation.observedAt))
            XCTAssertTrue(small.state.contains(copy.localized("offline")))
            let incomplete = copy.localInformation(saved.entries[0], rendered: false, small: true)
            XCTAssertEqual(incomplete.state, copy.localized("incomplete"))
            XCTAssertTrue(incomplete.stamp.isEmpty)
            XCTAssertTrue(small.spoken.contains(copy.localized("saved")))
            XCTAssertTrue(small.spoken.contains(copy.localized("source")))
            XCTAssertTrue(small.spoken.contains(copy.localized("basemap")))
            let pending = LocalRadarEntry(date: time.device, target: .currentLocation, state: .pending)
            let prompt = copy.localInformation(pending, rendered: true, small: true)
            XCTAssertEqual(prompt.spoken.components(separatedBy: "DPIP").count, 2)
            XCTAssertTrue(speech.contains(copy.localized("offline")))
            for name in ["invalid", "capacity", "location", "revoked", "expired", "outside", "choose", "none"] {
                XCTAssertNotEqual(copy.localized(name), "radar." + name)
            }
        }
    }
}
