import Foundation
import WidgetKit
import XCTest

final class SatelliteRefreshCoordinatorTests: XCTestCase {
    func testRetryAfterAtOperationBoundarySurvivesReconstruction() async throws {
        for delay: TimeInterval in [11.99, 12, 12.01] {
            for absolute in [false, true] {
                let fixture = makeFixture()
                let time = fixture.time
                let due = time.wall.addingTimeInterval(7_200)
                let value = absolute ? Self.httpDate(due) : "7200"
                let transport = RefreshTransport { _ in
                    XCTAssertNil(try fixture.store.tryAcquireWriter())
                    time.advance(by: delay)
                    throw SatelliteTileError.httpRetryAfter(status: 429, value: value)
                }
                let result = await fixture.coordinator(transport: transport).refresh()
                XCTAssertEqual(result.outcome, .deadlineExceeded)
                XCTAssertEqual(result.diagnostics.requests, 1)
                XCTAssertNil(try fixture.store.loadLatest())
                let expected = absolute ? due : time.wall.addingTimeInterval(7_200)
                XCTAssertEqual(result.nextEligibleRefresh, expected, "delay=\(delay), absolute=\(absolute)")
                time.advance(by: 1_201)
                let rebuilt = await fixture.coordinator().refresh()
                XCTAssertEqual(rebuilt.outcome, .throttled)
                XCTAssertEqual(rebuilt.diagnostics.requests, 0)
                XCTAssertEqual(rebuilt.nextEligibleRefresh, expected)
            }
        }
    }

    func testTimelineReprojectsStoredWaitAfterFinalCalibration() async throws {
        for correction: TimeInterval in [-86_400, -3_600, 3_600, 86_400] {
            for hold in [1_200, 7_200] {
                let fixture = makeFixture(offsets: [])
                let time = fixture.time
                let transport = RefreshTransport { _ in
                    if hold == 7_200 { throw SatelliteTileError.httpRetryAfter(status: 429, value: "7200") }
                    return .body(Self.list([]))
                }
                let first = await fixture.coordinator(transport: transport).refresh()
                XCTAssertEqual(first.nextEligibleRefresh, time.wall.addingTimeInterval(Double(hold)))
                let writer = try XCTUnwrap(fixture.store.tryAcquireWriter())
                let device = time.wall
                let clock = SatelliteRefreshClock(now: { time.wall }, deviceNow: { device }, instant: { time.elapsed })
                // On contention the result reads the attempt once, then the provider
                // samples time again. Change calibration exactly between these reads.
                let storage = RevalidatingStorage(store: fixture.store, beforeLock: {}, afterAttemptRead: {
                    if time.wall == device { time.advanceWall(by: correction) }
                })
                let provider = SatelliteTimelineProvider(coordinator: fixture.coordinator(clock: clock, storage: storage))
                let timeline = await withCheckedContinuation { continuation in
                    provider.getTimeline { continuation.resume(returning: $0) }
                }
                withExtendedLifetime(writer) {}
                XCTAssertEqual(time.wall, device.addingTimeInterval(correction))
                XCTAssertEqual(timeline.policy, .after(device.addingTimeInterval(Double(hold))))
                let requests = await fixture.transport.requests
                XCTAssertTrue(requests.isEmpty)
            }
        }
    }

    func testRetryDelayStartsAtReceiptBeforeClockSampling() async throws {
        let fixture = makeFixture()
        let time = fixture.time
        let start = time.wall
        let clock = SatelliteRefreshClock(now: {
            if time.elapsed == 2 { time.advance(by: 3) }
            return time.wall
        }, instant: { time.elapsed }, sleep: { try await time.sleep(until: $0) })
        let transport = RefreshTransport { _ in
            time.advance(by: 2)
            throw SatelliteTileError.httpRetryAfter(
                status: 503, value: Self.httpDate(start.addingTimeInterval(7_200)), responseDate: Self.httpDate(start)
            )
        }
        let result = await fixture.coordinator(transport: transport, clock: clock).refresh()
        XCTAssertEqual(result.nextEligibleRefresh, start.addingTimeInterval(7_202))
        XCTAssertEqual(result.diagnostics.requests, 1)
    }

    func testCancellationKeepsReceivedHoldOnlyWhileWriterIsOwned() async throws {
        let fixture = makeFixture()
        let time = fixture.time
        let gate = RefreshGate()
        let transport = RefreshTransport { _ in
            await gate.wait()
            XCTAssertNil(try fixture.store.tryAcquireWriter())
            throw SatelliteTileError.httpRetryAfter(status: 429, value: "7200")
        }
        let coordinator = fixture.coordinator(transport: transport)
        let task = Task { await coordinator.refresh() }
        await waitUntil { await transport.requests.count == 1 }
        task.cancel()
        let cancelled = await task.value
        XCTAssertEqual(cancelled.outcome, .cancelled)
        XCTAssertNil(try fixture.store.tryAcquireWriter())
        time.advance(by: 12)
        await gate.open()
        await waitUntil { (try? fixture.store.tryAcquireWriter()) != nil }
        let result = await fixture.coordinator().refresh()
        XCTAssertEqual(result.nextEligibleRefresh, time.wall.addingTimeInterval(7_200))
        XCTAssertEqual(result.diagnostics.requests, 0)
        XCTAssertNil(try fixture.store.loadLatest())
    }

    func testResponseAfterTimeoutAndWriterReleaseCannotChangeSuccessorState() async throws {
        let fixture = makeFixture()
        let channel = AsyncThrowingStream<Data, Error>.makeStream()
        let transport = RefreshTransport { _ in
            var iterator = channel.stream.makeAsyncIterator()
            guard let body = try await iterator.next() else { throw CancellationError() }
            return .body(body)
        }
        let task = Task { await fixture.coordinator(transport: transport).refresh() }
        await waitUntil { await transport.requests.count == 1 }
        fixture.time.advance(by: 12)
        let result = await task.value
        XCTAssertEqual(result.outcome, .deadlineExceeded)
        XCTAssertEqual(result.diagnostics.requests, 1)
        let writer = try XCTUnwrap(fixture.store.tryAcquireWriter())
        let successor = Data("successor".utf8)
        try writer.writeAttemptState(successor)
        channel.continuation.finish(throwing: SatelliteTileError.httpRetryAfter(status: 429, value: "7200"))
        withExtendedLifetime(writer) {}
        XCTAssertEqual(try fixture.store.loadAttemptState(), successor)
        XCTAssertNil(try fixture.store.loadLatest())
    }

    func testSatelliteLockOpenFailureAlreadyPreservesUsableCache() async throws {
        let fixture = makeFixture()
        try fixture.seed(0)
        let lock = fixture.container.appendingPathComponent("Library/Application Support/SatelliteWidget/v1/refresh.lock")
        try FileManager.default.moveItem(at: lock, to: lock.appendingPathExtension("original"))
        try FileManager.default.createDirectory(at: lock, withIntermediateDirectories: false)
        XCTAssertThrowsError(try fixture.store.tryAcquireWriter())
        let result = await fixture.coordinator().refresh()
        XCTAssertEqual(result.outcome, .storageFailure)
        XCTAssertEqual(result.observation?.observation, try SatelliteFixtures.observation())
        XCTAssertEqual(result.diagnostics.requests, 0)
    }

    func testColdStartPublishesOneGridAndSharesThrottleAcrossInstances() async throws {
        let fixture = makeFixture()
        let result = await fixture.coordinator().refresh()
        XCTAssertEqual(result.outcome, .refreshed)
        XCTAssertEqual(result.observation?.observation, try SatelliteFixtures.observation())
        XCTAssertEqual(result.observation?.png, try fixture.store.loadLatest()?.png)
        XCTAssertFalse(result.diagnostics.cacheHit)
        XCTAssertEqual(result.diagnostics.requests, 10)
        XCTAssertEqual(result.diagnostics.successfulTiles, 9)

        fixture.time.advance(by: 1_199)
        let throttled = await fixture.coordinator().refresh()
        XCTAssertEqual(throttled.outcome, .throttled)
        XCTAssertTrue(throttled.diagnostics.cacheHit)
        XCTAssertEqual(throttled.observation?.png, result.observation?.png)
        XCTAssertEqual(throttled.diagnostics.requests, 0)
        fixture.time.advance(by: 1)
        let due = await fixture.coordinator().refresh()
        XCTAssertEqual(due.outcome, .noUpdate)
        XCTAssertEqual(due.diagnostics.requests, 1)
    }

    func testWarmRefreshAdvancesButDoesNotRedownloadOrRegress() async throws {
        let fixture = makeFixture(nowOffset: 700, offsets: [0, 600])
        try fixture.seed(0)
        let result = await fixture.coordinator().refresh()
        XCTAssertEqual(result.outcome, .refreshed)
        XCTAssertTrue(result.diagnostics.cacheHit)
        XCTAssertEqual(result.observation?.observation, try SatelliteFixtures.observation(offset: 600))
        let oldList = RefreshTransport { _ in .body(Self.list([0])) }
        fixture.time.advance(by: 1_200)
        let previous = await fixture.coordinator(transport: oldList).refresh()
        XCTAssertEqual(previous.outcome, .noUpdate)
        XCTAssertEqual(previous.diagnostics.requests, 1)
        XCTAssertEqual(previous.observation?.png, result.observation?.png)
    }

    func testClockRollbackRebasesPersistedBackoffAcrossCoordinators() async throws {
        let transport = RefreshTransport { request in
            request.index == 0
                ? .failure(SatelliteTileError.httpRetryAfter(status: 503, value: "14400"))
                : .body(Data("[]".utf8))
        }
        let fixture = makeFixture(nowOffset: 86_400, transport: transport)
        let first = await fixture.coordinator().refresh()
        XCTAssertEqual(first.outcome, .transientNetworkFailure)

        fixture.time.advanceWall(by: -86_400)
        let corrected = await fixture.coordinator().refresh()
        XCTAssertEqual(corrected.outcome, .throttled)
        XCTAssertEqual(corrected.diagnostics.requests, 0)
        XCTAssertEqual(corrected.nextEligibleRefresh, fixture.time.wall.addingTimeInterval(14_400))

        fixture.time.advance(by: 14_399)
        let early = await fixture.coordinator().refresh()
        XCTAssertEqual(early.outcome, .throttled)
        fixture.time.advance(by: 1)
        let due = await fixture.coordinator().refresh()
        XCTAssertEqual(due.outcome, .noUpdate)
        XCTAssertEqual(due.diagnostics.requests, 1)
    }

    func testRelativeBackoffUsesRemainingElapsedTimeDuringClockCorrectionWithWriterHeld() async throws {
        let transport = RefreshTransport { request in
            request.index == 0
                ? .failure(SatelliteTileError.httpRetryAfter(status: 503, value: "14400"))
                : .body(Data("[]".utf8))
        }
        let fixture = makeFixture(nowOffset: 86_400, transport: transport)
        _ = await fixture.coordinator().refresh()
        let persisted = try fixture.store.loadAttemptState()

        fixture.time.advanceElapsed(to: 10_800)
        fixture.time.advanceWall(by: 10_800 - 86_400)
        let writer = try XCTUnwrap(fixture.store.tryAcquireWriter())
        let contended = await fixture.coordinator().refresh()
        withExtendedLifetime(writer) {}
        XCTAssertEqual(contended.outcome, .lockContention)
        XCTAssertEqual(contended.nextEligibleRefresh, fixture.time.wall.addingTimeInterval(3_600))
        XCTAssertEqual(try fixture.store.loadAttemptState(), persisted)
    }

    func testForwardClockCorrectionCannotBypassRelativeBackoff() async {
        let fixture = makeFixture(transport: RefreshTransport { request in
            request.index == 0
                ? .failure(SatelliteTileError.httpRetryAfter(status: 503, value: "14400"))
                : .body(Data("[]".utf8))
        })
        _ = await fixture.coordinator().refresh()

        fixture.time.advanceElapsed(to: 3_600)
        fixture.time.advanceWall(by: 3_600 + 86_400)
        let contended = await fixture.coordinator().refresh()
        XCTAssertEqual(contended.outcome, .throttled)
        XCTAssertEqual(contended.nextEligibleRefresh, fixture.time.wall.addingTimeInterval(10_800))

        fixture.time.advanceWall(by: 10_800 - 86_400)
        fixture.time.advanceElapsed(to: 14_400)
        let due = await fixture.coordinator().refresh()
        XCTAssertEqual(due.outcome, .noUpdate)
        XCTAssertEqual(due.diagnostics.requests, 1)
    }

    func testClockRollbackRetainsAbsoluteRetryAfterDate() async throws {
        let fixture = makeFixture(nowOffset: 86_400)
        let retryAt = fixture.time.wall.addingTimeInterval(14_400)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss 'GMT'"
        let header = formatter.string(from: retryAt)
        let transport = RefreshTransport { _ in
            .failure(SatelliteTileError.httpRetryAfter(status: 503, value: header))
        }
        let initial = await fixture.coordinator(transport: transport).refresh()
        XCTAssertEqual(initial.nextEligibleRefresh, retryAt)

        fixture.time.advanceWall(by: -86_400)
        let corrected = await fixture.coordinator(transport: transport).refresh()
        XCTAssertEqual(corrected.outcome, .throttled)
        XCTAssertEqual(corrected.diagnostics.requests, 0)
        XCTAssertEqual(corrected.nextEligibleRefresh, retryAt)
    }

    func testHTTPDateUsesResponseDateWhenDeviceClockIsOneDayAhead() async {
        let fixture = makeFixture(nowOffset: 86_400)
        let serverNow = fixture.time.wall.addingTimeInterval(-86_400)
        let responseDate = Self.httpDate(serverNow)
        let retryDate = Self.httpDate(serverNow.addingTimeInterval(14_400))
        let transport = RefreshTransport { request in
            request.index == 0
                ? .failure(SatelliteTileError.httpRetryAfter(status: 503, value: retryDate,
                                                             responseDate: responseDate))
                : .body(Data("[]".utf8))
        }
        let first = await fixture.coordinator(transport: transport).refresh()
        XCTAssertEqual(first.nextEligibleRefresh, fixture.time.wall.addingTimeInterval(14_400))
        fixture.time.advanceWall(by: -86_400)
        fixture.time.advance(by: 14_399)
        let early = await fixture.coordinator(transport: transport).refresh()
        XCTAssertEqual(early.outcome, .throttled)
        XCTAssertEqual(early.nextEligibleRefresh, serverNow.addingTimeInterval(14_400))
        fixture.time.advance(by: 1)
        let due = await fixture.coordinator(transport: transport).refresh()
        XCTAssertEqual(due.outcome, .noUpdate)
    }

    func testConcurrentRetryAfterResponsesKeepLongestDelayDuringCorrection() async throws {
        let fixture = makeFixture()
        let gate = RefreshGate()
        let serverNow = fixture.time.wall
        let responseDate = Self.httpDate(serverNow)
        let retryDate = Self.httpDate(serverNow.addingTimeInterval(12_000))
        let transport = RefreshTransport { request in
            if request.observation == nil { return .body(Self.list([0])) }
            await gate.wait()
            // Error headers reached the transport before peers could cancel it.
            if request.index == 1 {
                throw SatelliteTileError.httpRetryAfter(status: 503, value: retryDate, responseDate: responseDate)
            }
            throw SatelliteTileError.httpRetryAfter(status: 429, value: request.index == 2 ? "14400" : "7200")
        }
        let refresh = Task { await fixture.coordinator(transport: transport).refresh() }
        await waitUntil { await transport.activeTiles == 3 }
        fixture.time.advanceElapsed(to: 2)
        fixture.time.advanceWall(by: 86_402)
        await gate.open()
        let result = await refresh.value
        XCTAssertEqual(result.outcome, .transientNetworkFailure)
        XCTAssertEqual(result.diagnostics.requests, 4)
        XCTAssertEqual(result.diagnostics.retries, 0)
        XCTAssertEqual(result.nextEligibleRefresh, fixture.time.wall.addingTimeInterval(14_400))
        XCTAssertNil(try fixture.store.loadLatest())
    }

    func testInvalidConcurrentDelayCannotDisplaceAValidServerHold() async throws {
        let fixture = makeFixture()
        let gate = RefreshGate()
        let transport = RefreshTransport { request in
            if request.observation == nil { return .body(Self.list([0])) }
            await gate.wait()
            let header = request.index == 1 ? "7200" : "253402300799"
            throw SatelliteTileError.httpRetryAfter(status: 429, value: header)
        }
        let refresh = Task { await fixture.coordinator(transport: transport).refresh() }
        await waitUntil { await transport.activeTiles == 3 }
        await gate.open()
        let result = await refresh.value
        XCTAssertEqual(result.diagnostics.requests, 4)
        XCTAssertEqual(result.nextEligibleRefresh, fixture.time.wall.addingTimeInterval(7_200))
        let next = await fixture.coordinator().refresh()
        XCTAssertEqual(next.diagnostics.requests, 0)
        XCTAssertEqual(next.nextEligibleRefresh, result.nextEligibleRefresh)
    }

    func testNegativeCacheExpiresByElapsedTimeAfterForwardCorrection() async {
        let fixture = makeFixture()
        let transport = RefreshTransport { request in
            request.observation == nil ? .body(Self.list([0])) : .failure(SatelliteTileError.httpStatus(404))
        }
        var policy = SatelliteRefreshPolicy()
        policy.attemptInterval = 60
        let first = await fixture.coordinator(policy: policy, transport: transport).refresh()
        XCTAssertEqual(first.outcome, .incompleteObservation)

        fixture.time.advance(by: 60)
        fixture.time.advanceWall(by: 300)
        let early = await fixture.coordinator(policy: policy, transport: transport).refresh()
        XCTAssertEqual(early.diagnostics.requests, 1)
        fixture.time.advance(by: 1_140)
        let due = await fixture.coordinator(policy: policy, transport: transport).refresh()
        XCTAssertGreaterThan(due.diagnostics.requests, 1)
        XCTAssertEqual(due.outcome, .incompleteObservation)
    }

    func testFiltersFutureAndHardExpiredIncludingExactBoundaries() async throws {
        let boundary = makeFixture(nowOffset: 0, offsets: [-7_200, 120, 121])
        let result = await boundary.coordinator().refresh()
        XCTAssertEqual(result.observation?.observation, try SatelliteFixtures.observation(offset: 120))

        let rejected = makeFixture(nowOffset: 0, offsets: [-7_200, 121])
        try rejected.seed(-7_200)
        let empty = await rejected.coordinator().refresh()
        XCTAssertEqual(empty.outcome, .noUpdate)
        XCTAssertNil(empty.observation)
        XCTAssertEqual(empty.diagnostics.requests, 1)
        XCTAssertNotNil(try rejected.store.loadLatest())

        // An ineligible future slot must not hide a usable older slot.
        let future = makeFixture(nowOffset: 0, offsets: [-30, 400])
        try future.seed(-30)
        try future.seed(400)
        let old = await future.coordinator().refresh()
        XCTAssertEqual(old.observation?.observation, try SatelliteFixtures.observation(offset: -30))
        XCTAssertEqual(old.diagnostics.requests, 1)
    }

    func testWriterRevalidatesCacheAfterAcquiringLock() async throws {
        let fixture = makeFixture()
        let storage = RevalidatingStorage(store: fixture.store, beforeLock: {
            try fixture.seed(0)
        })
        let result = await fixture.coordinator(storage: storage).refresh()
        XCTAssertEqual(result.outcome, .noUpdate)
        XCTAssertEqual(result.diagnostics.requests, 1)
        XCTAssertTrue(result.diagnostics.cacheHit)
        XCTAssertEqual(result.observation?.observation, try SatelliteFixtures.observation())
    }

    func testSimulatedContentionReturnsCacheWithoutNetworkAndReleasedLockCanRefresh() async throws {
        let fixture = makeFixture(nowOffset: 700, offsets: [600])
        try fixture.seed(0)
        var held = try XCTUnwrap(fixture.store.tryAcquireWriter()) as SatelliteObservationStore.Writer?
        let result = await fixture.coordinator().refresh()
        XCTAssertEqual(result.outcome, .lockContention)
        XCTAssertEqual(result.observation?.observation, try SatelliteFixtures.observation())
        XCTAssertEqual(result.diagnostics.requests, 0)
        XCTAssertNotNil(held)
        held = nil
        let refreshed = await fixture.coordinator().refresh()
        XCTAssertEqual(refreshed.outcome, .refreshed)
    }

    func testConcurrentCallersShareOneRefreshWithThreeTileWorkers() async throws {
        let gate = RefreshGate()
        let transport = RefreshTransport { request in
            if request.observation == nil { return .body(Self.list([0])) }
            await gate.wait()
            return .body(SatelliteFixtures.webp[0])
        }
        let fixture = makeFixture(transport: transport)
        let coordinator = fixture.coordinator()
        let first = Task { await coordinator.refresh() }
        let second = Task { await coordinator.refresh() }
        let third = Task { await coordinator.refresh() }

        await waitUntil {
            let active = await transport.activeTiles
            let callers = await coordinator.activeCallerCount
            return active == 3 && callers == 3
        }
        await gate.open()
        let results = await [first.value, second.value, third.value]
        XCTAssertEqual(results.map(\.outcome), [.refreshed, .refreshed, .refreshed])
        let highWaterMark = await transport.peakTiles
        let requests = await transport.requests
        XCTAssertEqual(highWaterMark, 3)
        XCTAssertEqual(requests.count, 10)
        XCTAssertEqual(Set(requests.compactMap(\.coordinate)), Set(SatelliteTileGrid.coordinates))
    }

    func testOnlyLastCallerCancelsSharedWork() async throws {
        let gate = RefreshGate()
        let transport = RefreshTransport { request in
            if request.observation == nil { await gate.wait() }
            return Self.normalReply(request, offsets: [0])
        }
        let fixture = makeFixture(transport: transport)
        let coordinator = fixture.coordinator()
        let first = Task { await coordinator.refresh() }
        let second = Task { await coordinator.refresh() }

        await waitUntil { await coordinator.activeCallerCount == 2 }
        first.cancel()
        let cancelled = await first.value
        XCTAssertEqual(cancelled.outcome, .cancelled)
        await gate.open()
        let completed = await second.value
        XCTAssertEqual(completed.outcome, .refreshed)
        XCTAssertEqual(completed.diagnostics.requests, 10)
    }

    func testLastCallerCancelsActiveRequestAndLateResponseCannotCommit() async throws {
        let fixture = makeFixture(nowOffset: 700)
        let gate = RefreshGate()
        try fixture.seed(0)
        let original = try fixture.store.loadLatest()?.png
        let transport = RefreshTransport { request in
            if request.observation == nil { return .body(Self.list([600])) }
            // Even a transport which returns after cancellation cannot
            // publish. A new caller can use the cache while this work drains.
            await gate.wait()
            return .body(SatelliteFixtures.webp[0])
        }
        let coordinator = fixture.coordinator(transport: transport)
        let call = Task { await coordinator.refresh() }
        await waitUntil { await transport.activeTiles == 3 }
        call.cancel()
        let result = await call.value
        XCTAssertEqual(result.outcome, .cancelled)
        XCTAssertEqual(result.observation?.png, original)

        let draining = await coordinator.refresh()
        XCTAssertEqual(draining.outcome, .lockContention)
        XCTAssertEqual(draining.observation?.png, original)

        await gate.open()
        await waitUntil { await coordinator.refresh().outcome == .throttled }
        let after = await coordinator.refresh()
        XCTAssertEqual(after.outcome, .throttled)
        XCTAssertEqual(after.observation?.png, original)
        XCTAssertEqual(try fixture.store.loadLatest()?.png, original)
        let cancelled = await transport.cancelledRequests
        XCTAssertEqual(cancelled, 3)
        XCTAssertNotNil(try fixture.store.tryAcquireWriter())
    }

    func testExactRequestAndAggregateByteBoundaries() async throws {
        let bodyBytes = Self.list([600]).count + 9 * SatelliteFixtures.webp[0].count
        for (requestCap, byteCap, expected): (Int, Int, SatelliteRefreshOutcome) in [
            (10, bodyBytes, .refreshed),
            (9, bodyBytes, .budgetExhausted),
            (10, bodyBytes - 1, .budgetExhausted)
        ] {
            let fixture = makeFixture(nowOffset: 700, offsets: [600])
            try fixture.seed(0)
            let original = try fixture.store.loadLatest()?.png
            var policy = SatelliteRefreshPolicy()
            policy.maximumRequests = requestCap
            policy.tileConcurrency = 1
            policy.totalBytes = byteCap
            let result = await fixture.coordinator(policy: policy).refresh()
            XCTAssertEqual(result.outcome, expected)
            XCTAssertEqual(result.diagnostics.requests, requestCap)
            XCTAssertEqual(result.diagnostics.receivedBytes, min(
                byteCap, Self.list([600]).count + (requestCap - 1) * SatelliteFixtures.webp[0].count
            ))
            if expected != .refreshed { XCTAssertEqual(try fixture.store.loadLatest()?.png, original) }
        }
    }

    func testPerResponseCapsAndPartialRetryBytesAreCharged() async throws {
        let list = Self.list([0])
        let transport = RefreshTransport { request in
            if request.observation != nil { return .body(SatelliteFixtures.webp[0]) }
            if request.index == 0 { return .failure(URLError(.networkConnectionLost), partialBytes: 4) }
            return .body(list)
        }
        let fixture = makeFixture(transport: transport)
        let result = await fixture.coordinator().refresh()
        XCTAssertEqual(result.outcome, .refreshed)
        XCTAssertEqual(result.diagnostics.retries, 1)
        XCTAssertEqual(result.diagnostics.requests, 11)
        XCTAssertEqual(result.diagnostics.receivedBytes, list.count + 4 + 9 * SatelliteFixtures.webp[0].count)
        let requests = await transport.requests
        XCTAssertTrue(requests.filter { $0.observation == nil }.allSatisfy { $0.limit == 64 * 1_024 })
        XCTAssertTrue(requests.filter { $0.observation != nil }.allSatisfy { $0.limit == 256 * 1_024 })

        for capList in [true, false] {
            let fixture = makeFixture()
            var policy = SatelliteRefreshPolicy()
            if capList { policy.listBytes = list.count - 1 } else { policy.tileBytes = 1 }
            let result = await fixture.coordinator(policy: policy).refresh()
            XCTAssertEqual(result.outcome, .budgetExhausted)
            XCTAssertNil(try fixture.store.loadLatest())
        }
    }

    func testPerRequestAndNetworkDeadlinesCancelTransportUsingMonotonicTime() async throws {
        let fixture = makeFixture(nowOffset: 700)
        try fixture.seed(0)
        let clock = fixture.time
        let originalWallTime = clock.wall
        let transport = RefreshTransport { request in
            if request.observation == nil {
                clock.advanceElapsed(to: 8)
                return .body(Self.list([600]))
            }
            try await clock.sleep(until: 60)
            return .body(SatelliteFixtures.webp[0])
        }
        // Give the list a full virtual window so that only the absolute
        // network deadline cuts the tile timeout down to two seconds.
        var policy = SatelliteRefreshPolicy()
        policy.requestDuration = 9
        let task = Task { await fixture.coordinator(policy: policy, transport: transport).refresh() }
        await waitUntil { await transport.activeTiles == 3 }
        clock.advanceElapsed(to: 10)
        let result = await task.value
        XCTAssertEqual(clock.wall, originalWallTime)
        XCTAssertEqual(result.outcome, .deadlineExceeded)
        XCTAssertEqual(result.diagnostics.networkDuration, 10)
        XCTAssertEqual(result.observation?.observation, try SatelliteFixtures.observation())
        let requests = await transport.requests
        XCTAssertEqual(requests.map(\.timeout), [9, 2, 2, 2])
        let cancelled = await transport.cancelledRequests
        XCTAssertEqual(cancelled, 3)

        let single = makeFixture()
        let timeout = RefreshTransport { _ in
            try await single.time.sleep(until: 60)
            return .body(Self.list([0]))
        }
        let timed = Task { await single.coordinator(transport: timeout).refresh() }
        await waitUntil { await timeout.requests.count == 1 }
        single.time.advanceElapsed(to: 4)
        await waitUntil { await timeout.requests.count == 2 }
        single.time.advanceElapsed(to: 8)
        let timedOut = await timed.value
        XCTAssertEqual(timedOut.outcome, .transientNetworkFailure)
        XCTAssertEqual(timedOut.diagnostics.retries, 1)
        let timedOutCancellations = await timeout.cancelledRequests
        XCTAssertEqual(timedOutCancellations, 2)
    }

    func testEntireOperationDeadlineIsRecheckedWithPendingRecordBeforeRename() async throws {
        let fixture = makeFixture(nowOffset: 700, offsets: [600])
        try fixture.seed(0)
        let original = try fixture.store.loadLatest()?.png
        let pending = fixture.cacheDirectory.appendingPathComponent("observation.pending")
        let clock = SatelliteRefreshClock(now: { fixture.time.wall }, instant: {
            if let size = try? pending.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > 0 {
                fixture.time.advanceElapsed(to: 12)
            }
            return fixture.time.elapsed
        }, sleep: { try await fixture.time.sleep(until: $0) })
        let result = await fixture.coordinator(clock: clock).refresh()
        XCTAssertEqual(result.outcome, .deadlineExceeded)
        XCTAssertEqual(result.diagnostics.totalDuration, 12)
        XCTAssertEqual(result.diagnostics.successfulTiles, 9)
        XCTAssertEqual(try fixture.store.loadLatest()?.png, original)
        XCTAssertFalse(FileManager.default.fileExists(atPath: pending.path))
        XCTAssertNotNil(try fixture.store.tryAcquireWriter())
    }

    func testRepeatedTransientFailuresBackOffFortyThenSixtyMinutes() async throws {
        let transport = RefreshTransport { _ in .failure(URLError(.notConnectedToInternet)) }
        let fixture = makeFixture(transport: transport)
        try fixture.seed(0)
        let first = await fixture.coordinator().refresh()
        XCTAssertEqual(first.outcome, .transientNetworkFailure)
        XCTAssertEqual(first.diagnostics.requests, 2)
        XCTAssertEqual(first.diagnostics.retries, 1)
        fixture.time.advance(by: 39 * 60)
        let early = await fixture.coordinator().refresh()
        XCTAssertEqual(early.outcome, .throttled)
        fixture.time.advance(by: 60)
        let second = await fixture.coordinator().refresh()
        XCTAssertEqual(second.outcome, .transientNetworkFailure)
        fixture.time.advance(by: 59 * 60)
        let againEarly = await fixture.coordinator().refresh()
        XCTAssertEqual(againEarly.outcome, .throttled)
        fixture.time.advance(by: 60)
        let third = await fixture.coordinator().refresh()
        XCTAssertEqual(third.outcome, .transientNetworkFailure)
        XCTAssertEqual(third.observation?.png, first.observation?.png)
    }

    func testRetryAfterDeltaAndHTTPDateCanExceedBackoffCeiling() async throws {
        for httpDate in [false, true] {
            let fixture = makeFixture()
            let delay: TimeInterval = 4 * 60 * 60
            let date = fixture.time.wall.addingTimeInterval(delay)
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = TimeZone(secondsFromGMT: 0)
            formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss 'GMT'"
            let retryAfter = httpDate ? formatter.string(from: date) : "14400"
            let transport = RefreshTransport { request in
                if request.index == 0 {
                    return .failure(SatelliteTileError.httpRetryAfter(status: 503, value: retryAfter))
                }
                return .body(Data("[]".utf8))
            }
            let first = await fixture.coordinator(transport: transport).refresh()
            XCTAssertEqual(first.outcome, .transientNetworkFailure)
            XCTAssertEqual(first.diagnostics.requests, 1)
            fixture.time.advance(by: delay - 1)
            let early = await fixture.coordinator(transport: transport).refresh()
            XCTAssertEqual(early.outcome, .throttled)
            fixture.time.advance(by: 1)
            let due = await fixture.coordinator(transport: transport).refresh()
            XCTAssertEqual(due.outcome, .noUpdate)
        }
    }

    func testRateLimitWithoutRetryAfterUsesBackoffWithoutImmediateRetry() async throws {
        let transport = RefreshTransport { _ in .failure(SatelliteTileError.httpStatus(429)) }
        let fixture = makeFixture(transport: transport)
        let limited = await fixture.coordinator().refresh()
        XCTAssertEqual(limited.outcome, .transientNetworkFailure)
        XCTAssertEqual(limited.diagnostics.requests, 1)
        fixture.time.advance(by: 2_399)
        let early = await fixture.coordinator().refresh()
        XCTAssertEqual(early.outcome, .throttled)
    }

    func testFallbackOnlyForExplicitlyMissingColdCandidateAndCachesTheMiss() async throws {
        let transport = RefreshTransport { request in
            if request.observation == nil { return .body(Self.list([-600, 0, 600])) }
            if request.observation == Self.epoch + 600 {
                return .failure(SatelliteTileError.httpStatus(404))
            }
            return .body(SatelliteFixtures.webp[0])
        }
        let fixture = makeFixture(nowOffset: 700, transport: transport)
        var policy = SatelliteRefreshPolicy()
        policy.attemptInterval = 60
        let result = await fixture.coordinator(policy: policy).refresh()
        XCTAssertEqual(result.outcome, .refreshed)
        XCTAssertTrue(result.diagnostics.usedFallback)
        XCTAssertEqual(result.observation?.observation, try SatelliteFixtures.observation())

        fixture.time.advance(by: 60)
        let repeated = await fixture.coordinator(policy: policy).refresh()
        XCTAssertEqual(repeated.outcome, .incompleteObservation)
        XCTAssertEqual(repeated.diagnostics.requests, 1)
        XCTAssertEqual(repeated.observation?.png, result.observation?.png)

        let warm = makeFixture(nowOffset: 700, transport: transport)
        try warm.seed(-600)
        let withoutFallback = await warm.coordinator().refresh()
        XCTAssertEqual(withoutFallback.outcome, .incompleteObservation)
        XCTAssertFalse(withoutFallback.diagnostics.usedFallback)
        XCTAssertEqual(withoutFallback.observation?.observation, try SatelliteFixtures.observation(offset: -600))

        let tooFewRequests = makeFixture(nowOffset: 700, transport: transport)
        policy.maximumRequests = 9
        let noBudget = await tooFewRequests.coordinator(policy: policy).refresh()
        XCTAssertEqual(noBudget.outcome, .incompleteObservation)
        XCTAssertFalse(noBudget.diagnostics.usedFallback)
        XCTAssertNil(noBudget.observation)
    }

    func testFallbackAndRetryShareTheTwentyRequestCeiling() async throws {
        for cap in [19, 20] {
            let transport = RefreshTransport { request in
                if request.observation == nil { return .body(Self.list([0, 600])) }
                if request.observation == Self.epoch + 600, request.coordinate == SatelliteTileGrid.coordinates.last {
                    return .failure(SatelliteTileError.httpStatus(410))
                }
                if request.index == 10 { return .failure(URLError(.networkConnectionLost), partialBytes: 1) }
                return .body(SatelliteFixtures.webp[0])
            }
            let fixture = makeFixture(nowOffset: 700, transport: transport)
            var policy = SatelliteRefreshPolicy()
            policy.tileConcurrency = 1
            policy.maximumRequests = cap
            let result = await fixture.coordinator(policy: policy).refresh()
            XCTAssertEqual(result.outcome, cap == 20 ? .refreshed : .budgetExhausted)
            XCTAssertEqual(result.diagnostics.requests, cap)
            XCTAssertEqual(result.diagnostics.retries, 1)
            XCTAssertTrue(result.diagnostics.usedFallback)
            XCTAssertEqual(result.observation?.observation, cap == 20 ? try SatelliteFixtures.observation() : nil)
        }
    }

    func testColdMissingCandidateWithoutTimeForFallback() async throws {
        let fixture = makeFixture(nowOffset: 700)
        let transport = RefreshTransport { request in
            if request.observation == nil { return .body(Self.list([0, 600])) }
            if request.index == 1 {
                fixture.time.advanceElapsed(to: 3.5)
                return .body(SatelliteFixtures.webp[0])
            }
            fixture.time.advanceElapsed(to: 7)
            return .failure(SatelliteTileError.httpStatus(404))
        }
        var policy = SatelliteRefreshPolicy()
        policy.tileConcurrency = 1
        let result = await fixture.coordinator(policy: policy, transport: transport).refresh()
        XCTAssertEqual(result.outcome, .incompleteObservation)
        XCTAssertFalse(result.diagnostics.usedFallback)
        XCTAssertNil(try fixture.store.loadLatest())
    }

    func testGIFSentinelSupportsFallbackWhileInvalidImageryPreservesGoodCache() async throws {
        let fixture = makeFixture(nowOffset: 700)
        let gif = RefreshTransport { request in
            if request.observation == Self.epoch + 600 { return .body(SatelliteFixtures.gifSentinel) }
            return Self.normalReply(request, offsets: [0, 600])
        }
        let fallback = await fixture.coordinator(transport: gif).refresh()
        XCTAssertEqual(fallback.outcome, .refreshed)
        XCTAssertTrue(fallback.diagnostics.usedFallback)
        let invalid = RefreshTransport { request in
            if request.observation != nil { return .body(SatelliteFixtures.smallWebP) }
            return .body(Self.list([0, 600]))
        }
        fixture.time.advance(by: 1_200)
        let failed = await fixture.coordinator(transport: invalid).refresh()
        XCTAssertEqual(failed.outcome, .incompleteObservation)
        XCTAssertFalse(failed.diagnostics.usedFallback)
        XCTAssertEqual(try fixture.store.loadLatest()?.png, fallback.observation?.png)
    }

    func testRecoversSameTimestampFromCorruptSlotAndCleansInterruptedWrites() async throws {
        let fixture = makeFixture(nowOffset: 700, offsets: [600])
        try fixture.seed(0)
        try fixture.seed(600)
        let second = fixture.cacheDirectory.appendingPathComponent("observation-b.record")
        let pending = fixture.cacheDirectory.appendingPathComponent("observation.pending")
        try Data([0xff]).write(to: second)
        try Data([0xff]).write(to: pending)
        XCTAssertEqual(try fixture.store.loadLatest()?.observation, try SatelliteFixtures.observation())

        let result = await fixture.coordinator().refresh()
        XCTAssertEqual(result.outcome, .refreshed)
        XCTAssertEqual(try fixture.store.loadLatest()?.observation, try SatelliteFixtures.observation(offset: 600))
        XCTAssertFalse(FileManager.default.fileExists(atPath: pending.path))
    }

    func testKnownStorageFailureSkipsNetworkAndPreservesLastGoodSlot() async throws {
        let fixture = makeFixture(nowOffset: 700, offsets: [600])
        try fixture.seed(0)
        let original = try fixture.store.loadLatest()?.png
        let broken = fixture.cacheDirectory.appendingPathComponent("observation-b.record")
        try FileManager.default.createDirectory(at: broken, withIntermediateDirectories: false)
        let result = await fixture.coordinator().refresh()
        XCTAssertEqual(result.outcome, .storageFailure)
        XCTAssertEqual(result.diagnostics.requests, 0)
        XCTAssertEqual(result.observation?.png, original)
        XCTAssertEqual(try fixture.store.loadLatest()?.png, original)

        let noContainer = await SatelliteRefreshCoordinator(
            store: nil, transport: fixture.transport, clock: fixture.time.clock
        ).refresh()
        XCTAssertEqual(noContainer.outcome, .storageFailure)
        let traffic = await fixture.transport.requests
        XCTAssertTrue(traffic.isEmpty)
    }

    func testFailedPublicationAndInvalidListKeepTheOriginalRecord() async throws {
        let fixture = makeFixture(nowOffset: 700)
        try fixture.seed(0)
        let original = try fixture.store.loadLatest()?.png
        let destination = fixture.cacheDirectory.appendingPathComponent("observation-b.record")
        let failing = RefreshTransport { request in
            if request.observation == nil {
                try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: false)
            }
            return Self.normalReply(request, offsets: [600])
        }
        let failed = await fixture.coordinator(transport: failing).refresh()
        XCTAssertEqual(failed.outcome, .storageFailure)
        XCTAssertEqual(failed.diagnostics.successfulTiles, 9)
        XCTAssertEqual(failed.observation?.png, original)
        XCTAssertEqual(try fixture.store.loadLatest()?.png, original)
        XCTAssertFalse(FileManager.default.fileExists(
            atPath: fixture.cacheDirectory.appendingPathComponent("observation.pending").path
        ))
        XCTAssertNotNil(try fixture.store.tryAcquireWriter())

        try FileManager.default.removeItem(at: destination)
        fixture.time.advance(by: 1_200)
        let malformed = RefreshTransport { _ in .body(Data("[1,0]".utf8)) }
        let invalid = await fixture.coordinator(transport: malformed).refresh()
        XCTAssertEqual(invalid.outcome, .invalidObservationList)
        XCTAssertEqual(invalid.diagnostics.requests, 1)
        XCTAssertEqual(invalid.observation?.png, original)
    }

    private func makeFixture(
        nowOffset: Int64 = 200,
        offsets: [Int64] = [0],
        transport: RefreshTransport? = nil
    ) -> RefreshFixture {
        let fixture = RefreshFixture(
            container: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString),
            time: ManualRefreshTime(wall: Date(timeIntervalSince1970: TimeInterval(Self.epoch + nowOffset))),
            transport: transport ?? RefreshTransport { Self.normalReply($0, offsets: offsets) }
        )
        addTeardownBlock {
            if FileManager.default.fileExists(atPath: fixture.container.path) {
                try FileManager.default.removeItem(at: fixture.container)
            }
        }
        return fixture
    }

    private func waitUntil(
        _ condition: () async -> Bool,
        file: StaticString = #filePath, line: UInt = #line
    ) async {
        let deadline = Date().addingTimeInterval(5)
        while Date() < deadline {
            if await condition() { return }
            try? await Task.sleep(nanoseconds: 1_000_000)
        }
        XCTFail("Timed out waiting for the test synchronization point", file: file, line: line)
    }

    private static let epoch: Int64 = 1_796_638_800

    private static func httpDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss 'GMT'"
        return formatter.string(from: date)
    }

    private static func list(_ offsets: [Int64]) -> Data {
        guard let first = offsets.first else { return Data("[]".utf8) }
        let deltas = zip(offsets.dropFirst(), offsets).map { $0 - $1 }
        return Data(("[" + ([epoch + first] + deltas).map(String.init).joined(separator: ",") + "]").utf8)
    }

    private static func normalReply(_ request: RefreshTransport.Request, offsets: [Int64]) -> RefreshTransport.Reply {
        .body(request.observation == nil ? list(offsets) : SatelliteFixtures.webp[0])
    }
}

private struct RefreshFixture: Sendable {
    let container: URL
    let time: ManualRefreshTime
    let transport: RefreshTransport
    var cacheDirectory: URL { container.appendingPathComponent("Library/Caches/SatelliteWidget/v1") }
    var store: SatelliteObservationStore { .init(containerURL: container) }

    func coordinator(
        policy: SatelliteRefreshPolicy = .init(),
        transport: RefreshTransport? = nil,
        clock: SatelliteRefreshClock? = nil,
        storage: (any SatelliteRefreshStorage)? = nil
    ) -> SatelliteRefreshCoordinator {
        .init(store: storage ?? store, transport: transport ?? self.transport, clock: clock ?? time.clock, policy: policy)
    }

    func seed(_ offset: Int64) throws {
        let mosaic = try SatelliteFixtures.mosaic(offset: offset)
        XCTAssertTrue(try store.save(mosaic, downloadCompletedAt: time.wall, committedAt: time.wall))
    }
}

private struct RevalidatingStorage: SatelliteRefreshStorage {
    let store: SatelliteObservationStore
    let beforeLock: @Sendable () throws -> Void
    var afterAttemptRead: (@Sendable () -> Void)? = nil

    func loadLatest(accepting: (SatelliteObservation) -> Bool) throws -> SatelliteStoredObservation? {
        try store.loadLatest(accepting: accepting)
    }

    func loadAttemptState() throws -> Data? {
        defer { afterAttemptRead?() }
        return try store.loadAttemptState()
    }

    func tryAcquireWriter() throws -> SatelliteObservationStore.Writer? {
        try beforeLock()
        return try store.tryAcquireWriter()
    }
}

private actor RefreshTransport: SatelliteHTTPTransport {
    struct Request: Sendable {
        let index: Int
        let observation: Int64?
        let coordinate: SatelliteTileCoordinate?
        let limit: Int
        let timeout: TimeInterval
    }

    enum Reply: Sendable {
        case body(Data)
        case partialFailure(any Error, Int)

        static func failure(_ error: any Error, partialBytes: Int = 0) -> Self {
            .partialFailure(error, partialBytes)
        }
    }

    private let reply: @Sendable (Request) async throws -> Reply
    private(set) var requests: [Request] = []
    private(set) var activeTiles = 0
    private(set) var peakTiles = 0
    private(set) var cancelledRequests = 0

    init(_ reply: @escaping @Sendable (Request) async throws -> Reply) {
        self.reply = reply
    }

    func data(
        for request: URLRequest,
        maximumBytes: Int,
        mimeType: String,
        accountBytes: (@Sendable (Int) throws -> Void)?
    ) async throws -> Data {
        let components = request.url?.pathComponents ?? []
        let isTile = mimeType == "image/webp"
        let coordinate: SatelliteTileCoordinate?
        let observation: Int64?
        if isTile {
            let path = Array(components.suffix(4))
            guard path.count == 4, let timestamp = Int64(path[0]), let z = Int(path[1]), let x = Int(path[2]),
                  let y = Int(path[3].replacingOccurrences(of: ".webp", with: "")) else {
                throw SatelliteTileError.invalidResponse
            }
            coordinate = .init(z: z, x: x, y: y)
            observation = timestamp
        } else {
            coordinate = nil
            observation = nil
        }
        let entry = Request(index: requests.count, observation: observation, coordinate: coordinate,
                            limit: maximumBytes, timeout: request.timeoutInterval)
        requests.append(entry)
        if isTile {
            activeTiles += 1
            peakTiles = max(peakTiles, activeTiles)
        }
        defer { if isTile { activeTiles -= 1 } }
        do {
            let response = try await reply(entry)
            try Task.checkCancellation()
            switch response {
            case .body(let data):
                try accountBytes?(data.count)
                return data
            case .partialFailure(let error, let count):
                try accountBytes?(count)
                throw error
            }
        } catch {
            if Task.isCancelled { cancelledRequests += 1 }
            throw error
        }
    }
}

private actor RefreshGate {
    private var opened = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    func wait() async {
        if opened { return }
        await withCheckedContinuation { waiters.append($0) }
    }

    func open() {
        opened = true
        let pending = waiters
        waiters.removeAll()
        for waiter in pending { waiter.resume() }
    }
}

private final class ManualRefreshTime: @unchecked Sendable {
    private struct Timer {
        let deadline: TimeInterval
        let continuation: CheckedContinuation<Void, Error>
    }

    private let lock = NSLock()
    private var effectiveNow: Date
    private var monotonic: TimeInterval = 0
    private var timers: [UUID: Timer] = [:]

    init(wall: Date) { effectiveNow = wall }

    var wall: Date { lock.withLock { effectiveNow } }
    var elapsed: TimeInterval { lock.withLock { monotonic } }
    var clock: SatelliteRefreshClock {
        .init(now: { self.wall }, instant: { self.elapsed }, sleep: { try await self.sleep(until: $0) })
    }

    func advance(by seconds: TimeInterval) {
        advanceWall(by: seconds)
        advanceElapsed(to: elapsed + seconds)
    }

    func advanceWall(by seconds: TimeInterval) {
        lock.withLock { effectiveNow.addTimeInterval(seconds) }
    }

    func advanceElapsed(to seconds: TimeInterval) {
        let due = lock.withLock {
            monotonic = max(monotonic, seconds)
            let due = timers.filter { $0.value.deadline <= monotonic }
            for key in due.keys { timers[key] = nil }
            return due.values.map(\.continuation)
        }
        for continuation in due { continuation.resume() }
    }

    func sleep(until deadline: TimeInterval) async throws {
        let id = UUID()
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                lock.withLock {
                    if Task.isCancelled {
                        continuation.resume(throwing: CancellationError())
                    } else if monotonic >= deadline {
                        continuation.resume()
                    } else {
                        timers[id] = Timer(deadline: deadline, continuation: continuation)
                    }
                }
            }
        } onCancel: {
            let timer = self.lock.withLock { self.timers.removeValue(forKey: id) }
            timer?.continuation.resume(throwing: CancellationError())
        }
    }
}
