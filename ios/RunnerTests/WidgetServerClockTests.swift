import Foundation
import XCTest

final class WidgetServerClockTests: XCTestCase {
    func testStartsUnsynchronized() async {
        let clock = makeClock()

        let hasSynchronized = await clock.hasSynchronized

        XCTAssertFalse(hasSynchronized)
    }

    func testSuccessfulSyncCreatesAnchor() async {
        let monotonic = TestMonotonicClock(milliseconds: 400)
        let clock = makeClock(
            monotonic: monotonic,
            source: ScriptedServerTimeSource(results: [.success(10_000)])
        )

        let succeeded = await clock.synchronize()
        let hasSynchronized = await clock.hasSynchronized
        let calibratedNow = await clock.calibratedNowUnixMilliseconds()

        XCTAssertTrue(succeeded)
        XCTAssertTrue(hasSynchronized)
        XCTAssertEqual(calibratedNow, 10_000)
    }

    func testCalibratedNowAdvancesWithMonotonicElapsedTime() async {
        let monotonic = TestMonotonicClock(milliseconds: 400)
        let clock = makeClock(
            monotonic: monotonic,
            source: ScriptedServerTimeSource(results: [.success(10_000)])
        )
        let synchronized = await clock.synchronize()
        XCTAssertTrue(synchronized)

        monotonic.set(milliseconds: 1_900)
        let calibratedNow = await clock.calibratedNowUnixMilliseconds()

        XCTAssertEqual(calibratedNow, 11_500)
    }

    func testDeviceWallClockJumpDoesNotMoveCalibratedNow() async {
        let wallClock = TestWallClock(milliseconds: 10_000)
        let monotonic = TestMonotonicClock(milliseconds: 400)
        let clock = makeClock(
            wallClock: wallClock,
            monotonic: monotonic,
            source: ScriptedServerTimeSource(results: [.success(20_000)])
        )
        let synchronized = await clock.synchronize()
        XCTAssertTrue(synchronized)
        monotonic.set(milliseconds: 900)
        let beforeJump = await clock.calibratedNowUnixMilliseconds()

        wallClock.set(milliseconds: 9_999_999)
        let afterJump = await clock.calibratedNowUnixMilliseconds()

        XCTAssertEqual(beforeJump, 20_500)
        XCTAssertEqual(afterJump, beforeJump)
    }

    func testFailedLaterSyncPreservesPreviousAnchor() async {
        let monotonic = TestMonotonicClock(milliseconds: 100)
        let source = ScriptedServerTimeSource(
            results: [
                .success(10_000),
                .failure(WidgetSNTPError.allHostsFailed),
            ]
        )
        let clock = makeClock(monotonic: monotonic, source: source)
        let firstSyncSucceeded = await clock.synchronize()
        XCTAssertTrue(firstSyncSucceeded)
        monotonic.set(milliseconds: 600)

        let secondSyncSucceeded = await clock.synchronize()
        let hasSynchronized = await clock.hasSynchronized
        let calibratedNow = await clock.calibratedNowUnixMilliseconds()

        XCTAssertFalse(secondSyncSucceeded)
        XCTAssertTrue(hasSynchronized)
        XCTAssertEqual(calibratedNow, 10_500)
    }

    func testZeroOffsetIsStillSynchronized() async {
        let wallClock = TestWallClock(milliseconds: 10_000)
        let clock = makeClock(
            wallClock: wallClock,
            source: ScriptedServerTimeSource(results: [.success(10_000)])
        )

        let synchronized = await clock.synchronize()
        XCTAssertTrue(synchronized)
        let sample = await clock.currentWeatherSnapshotTime()
        let hasSynchronized = await clock.hasSynchronized

        XCTAssertTrue(hasSynchronized)
        XCTAssertEqual(sample.calibratedTimeOffsetMilliseconds, 0)
    }

    func testSnapshotOffsetIsCalibratedMinusDevice() async {
        let aheadClock = makeClock(
            wallClock: TestWallClock(milliseconds: 15_000),
            source: ScriptedServerTimeSource(results: [.success(10_000)])
        )
        let aheadSynchronized = await aheadClock.synchronize()
        XCTAssertTrue(aheadSynchronized)

        let behindClock = makeClock(
            wallClock: TestWallClock(milliseconds: 5_000),
            source: ScriptedServerTimeSource(results: [.success(10_000)])
        )
        let behindSynchronized = await behindClock.synchronize()
        XCTAssertTrue(behindSynchronized)

        let aheadSample = await aheadClock.currentWeatherSnapshotTime()
        let behindSample = await behindClock.currentWeatherSnapshotTime()
        XCTAssertEqual(aheadSample.calibratedTimeOffsetMilliseconds, -5_000)
        XCTAssertEqual(behindSample.calibratedTimeOffsetMilliseconds, 5_000)
    }

    func testSnapshotTimeUsesOneLogicalClockSample() async {
        let wallClock = TestWallClock(milliseconds: 8_000)
        let monotonic = TestMonotonicClock(milliseconds: 100)
        let clock = makeClock(
            wallClock: wallClock,
            monotonic: monotonic,
            source: ScriptedServerTimeSource(results: [.success(10_000)])
        )
        let synchronized = await clock.synchronize()
        XCTAssertTrue(synchronized)
        monotonic.set(milliseconds: 350)
        wallClock.resetReadCount()
        monotonic.resetReadCount()

        let sample = await clock.currentWeatherSnapshotTime()

        XCTAssertEqual(sample.calibratedNowUnixMilliseconds, 10_250)
        XCTAssertEqual(sample.calibratedTimeOffsetMilliseconds, 2_250)
        XCTAssertEqual(wallClock.readCount, 1)
        XCTAssertEqual(monotonic.readCount, 1)
    }

    func testConcurrentSyncCallsShareUnderlyingWork() async {
        let source = GatedServerTimeSource()
        let clock = makeClock(source: source)

        let first = Task { await clock.synchronize() }
        while await source.callCount == 0 {
            await Task.yield()
        }
        let second = Task { await clock.synchronize() }
        for _ in 0..<20 {
            await Task.yield()
        }

        let callsBeforeCompletion = await source.callCount
        XCTAssertEqual(callsBeforeCompletion, 1)
        await source.succeed(with: 10_000)
        let firstResult = await first.value
        let secondResult = await second.value
        let finalCallCount = await source.callCount
        XCTAssertTrue(firstResult)
        XCTAssertTrue(secondResult)
        XCTAssertEqual(finalCallCount, 1)
    }

    func testSatelliteClockUsesDeviceFallbackAndProjectsFromCalibratedTime() async {
        let wall = TestWallClock(milliseconds: 4_125)
        let monotonic = TestMonotonicClock(milliseconds: 100)
        let source = ScriptedServerTimeSource(results: [.success(904_125)])
        let server = makeClock(wallClock: wall, monotonic: monotonic, source: source)
        let satellite = SatelliteRefreshClock(serverClock: server)

        let fallback = await satellite.timelineTime()
        XCTAssertEqual(fallback.effective, fallback.device)
        XCTAssertEqual(fallback.device, Date(timeIntervalSince1970: 4.125))
        let unsynchronizedCalls = await source.callCount
        XCTAssertEqual(unsynchronizedCalls, 0)

        let synchronized = await server.synchronize()
        XCTAssertTrue(synchronized)
        monotonic.set(milliseconds: 850)
        let sample = await satellite.timelineTime()
        XCTAssertEqual(sample.device, fallback.device)
        XCTAssertEqual(sample.effective.timeIntervalSince(sample.device), 900.75, accuracy: 0.000_001)
        let calls = await source.callCount
        XCTAssertEqual(calls, 1)
    }

    func testOuterTimeoutLeavesClockUnsynchronizedWithoutWaiting() async {
        let source = ScriptedServerTimeSource(results: [.success(10_000)])
        let timeoutRunner = ScriptedTimeoutRunner(
            results: [.failure(WidgetServerClockError.timedOut)]
        )
        let clock = WidgetServerClock(
            deviceClock: TestWallClock(milliseconds: 4_000),
            monotonicClock: TestMonotonicClock(milliseconds: 0),
            serverTimeSource: source,
            timeoutRunner: timeoutRunner
        )

        let succeeded = await clock.synchronize()
        let hasSynchronized = await clock.hasSynchronized
        let callCount = await source.callCount
        let timeouts = await timeoutRunner.timeouts

        XCTAssertFalse(succeeded)
        XCTAssertFalse(hasSynchronized)
        XCTAssertEqual(callCount, 0)
        // The default covers the whole source chain, not one request: SNTP's
        // primary→backup fallback is 2 hosts × 3s, and the HTTP `/ntp` stage
        // behind it adds 2s more.
        XCTAssertEqual(timeouts, [10])
    }

    func testOuterTimeoutPreservesExistingAnchor() async {
        let monotonic = TestMonotonicClock(milliseconds: 100)
        let timeoutRunner = ScriptedTimeoutRunner(
            results: [
                .success(10_000),
                .failure(WidgetServerClockError.timedOut),
            ]
        )
        let clock = WidgetServerClock(
            deviceClock: TestWallClock(milliseconds: 4_000),
            monotonicClock: monotonic,
            serverTimeSource:
                ScriptedServerTimeSource(results: [.success(99_999)]),
            timeoutRunner: timeoutRunner
        )
        let firstSucceeded = await clock.synchronize()
        monotonic.set(milliseconds: 600)

        let secondSucceeded = await clock.synchronize()
        let hasSynchronized = await clock.hasSynchronized
        let calibratedNow = await clock.calibratedNowUnixMilliseconds()

        XCTAssertTrue(firstSucceeded)
        XCTAssertFalse(secondSucceeded)
        XCTAssertTrue(hasSynchronized)
        XCTAssertEqual(calibratedNow, 10_500)
    }

    func testSameBootRestoresAnchorAcrossClockInstancesAndWallChanges() async throws {
        let directory = temporaryDirectory()
        let store = WidgetFileClockAnchorStore(containerURL: directory)
        let boot = UUID()
        let monotonic = BootClock(milliseconds: 10, boot: boot)
        let first = persistentClock(
            store, monotonic: monotonic, wall: TestWallClock(milliseconds: 20_000),
            results: [.success(20_000)]
        )
        let synchronized = await first.synchronize()
        XCTAssertTrue(synchronized)
        let firstSample = await first.sample()
        XCTAssertEqual(firstSample.source, .synchronized)
        XCTAssertEqual(firstSample.snapshotTime.calibratedTimeOffsetMilliseconds, 0)

        let wall = TestWallClock(milliseconds: 8_000)
        // An hour of continuous elapsed time, including time spent asleep.
        let later = BootClock(milliseconds: 3_600_010, boot: boot)
        let restored = persistentClock(store, monotonic: later, wall: wall, results: [])
        let resynchronized = await restored.synchronize()
        XCTAssertFalse(resynchronized)
        let beforeJump = await restored.sample()
        XCTAssertEqual(beforeJump.source, .persisted)
        XCTAssertEqual(beforeJump.effectiveUnixMilliseconds, 3_620_000)
        wall.set(milliseconds: 8_000_000)
        let afterJump = await restored.sample()
        XCTAssertEqual(afterJump.effectiveUnixMilliseconds, beforeJump.effectiveUnixMilliseconds)
        XCTAssertEqual(afterJump.deviceUnixMilliseconds, 8_000_000)
        let satellite = await SatelliteRefreshClock(serverClock: restored).timelineTime()
        XCTAssertEqual(satellite.effective, Date(timeIntervalSince1970: 3_620))
        XCTAssertEqual(satellite.device, Date(timeIntervalSince1970: 8_000))
    }

    func testMissingBootIdentityIsProcessLocalAndRebootRejectsDiskAnchor() async throws {
        let store = WidgetFileClockAnchorStore(containerURL: temporaryDirectory())
        let boot = UUID()
        let wall = TestWallClock(milliseconds: 1_000)
        let known = persistentClock(
            store, monotonic: BootClock(milliseconds: 1, boot: boot),
            wall: wall, results: [.success(2_000)]
        )
        _ = await known.synchronize()
        for identifier in [nil, UUID()] {
            let clock = persistentClock(
                store, monotonic: BootClock(milliseconds: 2, boot: identifier),
                wall: wall, results: [.success(3_000)]
            )
            let initial = await clock.sample()
            XCTAssertEqual(initial.source, .device)
            XCTAssertEqual(initial.effective, initial.device)
            _ = await clock.synchronize()
            let calibrated = await clock.sample()
            XCTAssertEqual(calibrated.source, .synchronized)
            XCTAssertEqual(calibrated.effectiveUnixMilliseconds, 3_000)
            if identifier == nil {
                XCTAssertEqual(store.load(boot: boot, at: 2)?.serverUnixMilliseconds, 2_000)
            }
        }
    }

    func testExpiredFutureAndMalformedAnchorsCannotCalibrate() throws {
        let directory = temporaryDirectory()
        let store = WidgetFileClockAnchorStore(containerURL: directory)
        let boot = UUID()
        let clock = BootClock(milliseconds: 1_000, boot: boot)
        try store.publish(
            WidgetClockAnchor(serverUnixMilliseconds: 10_000, monotonicMilliseconds: 1_000,
                              requestStartedMilliseconds: 999, bootSessionIdentifier: boot),
            using: clock
        )
        XCTAssertNil(store.load(boot: boot, at: 999))
        XCTAssertNil(store.load(boot: boot, at: 86_401_000))
        let url = directory.appendingPathComponent("WidgetSnapshots/server-clock.json")
        try Data(repeating: 0x20, count: 1_025).write(to: url)
        XCTAssertNil(store.load(boot: boot, at: 1_001))
        try Data(#"{"schemaVersion":1}"#.utf8).write(to: url)
        XCTAssertNil(store.load(boot: boot, at: 1_001))
    }

    func testSleepOrWallDiscontinuityCannotPersistAnOldResponse() async {
        for elapsed: Int64 in [100, 3_600_000] {
            let store = WidgetFileClockAnchorStore(containerURL: temporaryDirectory())
            let wall = TestWallClock(milliseconds: 1_000)
            let monotonic = TestMonotonicClock(milliseconds: 10, boot: UUID())
            let source = GatedServerTimeSource()
            func make() -> WidgetServerClock {
                WidgetServerClock(deviceClock: wall, monotonicClock: monotonic,
                    serverTimeSource: source, timeoutRunner: PassthroughServerClockTimeoutRunner(), anchorStore: store)
            }
            let clock = make()
            let task = Task { await clock.synchronize() }
            while await source.callCount == 0 { await Task.yield() }
            monotonic.set(milliseconds: 10 + elapsed)
            wall.set(milliseconds: 3_601_000)
            await source.succeed(with: 2_000)
            let accepted = await task.value
            XCTAssertFalse(accepted)
            for instance in [clock, make()] {
                let sample = await instance.sample()
                XCTAssertEqual(sample.source, .device)
            }
        }
    }

    func testDelayedOlderCalibrationCannotReplaceNewerCalibration() async {
        let store = WidgetFileClockAnchorStore(containerURL: temporaryDirectory())
        let boot = UUID()
        let wall = TestWallClock(milliseconds: 1_000)
        let monotonic = TestMonotonicClock(milliseconds: 10, boot: boot)
        let delayed = GatedServerTimeSource()
        let first = WidgetServerClock(
            deviceClock: wall, monotonicClock: monotonic,
            serverTimeSource: delayed, timeoutRunner: PassthroughServerClockTimeoutRunner(),
            anchorStore: store
        )
        let task = Task { await first.synchronize() }
        while await delayed.callCount == 0 { await Task.yield() }
        monotonic.set(milliseconds: 20)
        let newer = WidgetServerClock(
            deviceClock: wall, monotonicClock: monotonic,
            serverTimeSource: ScriptedServerTimeSource(results: [.success(30_000)]),
            timeoutRunner: PassthroughServerClockTimeoutRunner(), anchorStore: store
        )
        _ = await newer.synchronize()
        monotonic.set(milliseconds: 30)
        await delayed.succeed(with: 20_000)
        _ = await task.value
        let value = await first.sample()
        XCTAssertEqual(value.source, .persisted)
        XCTAssertEqual(value.effectiveUnixMilliseconds, 30_010)
    }

    private func temporaryDirectory() -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    private func persistentClock(
        _ store: WidgetFileClockAnchorStore, monotonic: BootClock,
        wall: TestWallClock, results: [Result<Int64, Error>]
    ) -> WidgetServerClock {
        WidgetServerClock(
            deviceClock: wall, monotonicClock: monotonic,
            serverTimeSource: ScriptedServerTimeSource(results: results),
            timeoutRunner: PassthroughServerClockTimeoutRunner(), anchorStore: store
        )
    }

    private func makeClock(
        wallClock: TestWallClock = TestWallClock(milliseconds: 1_000),
        monotonic: TestMonotonicClock =
            TestMonotonicClock(milliseconds: 0),
        source: any WidgetServerTimeSource =
            ScriptedServerTimeSource(results: [.success(2_000)])
    ) -> WidgetServerClock {
        WidgetServerClock(
            deviceClock: wallClock,
            monotonicClock: monotonic,
            serverTimeSource: source,
            timeoutRunner: PassthroughServerClockTimeoutRunner()
        )
    }
}

private actor GatedServerTimeSource: WidgetServerTimeSource {
    private(set) var callCount = 0
    private var continuation: CheckedContinuation<Int64, Error>?

    func serverTimeUnixMilliseconds() async throws -> Int64 {
        callCount += 1
        return try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
        }
    }

    func succeed(with value: Int64) {
        continuation?.resume(returning: value)
        continuation = nil
    }
}

private actor ScriptedTimeoutRunner: WidgetServerClockTimeoutRunning {
    private(set) var timeouts: [TimeInterval] = []
    private var results: [Result<Int64, Error>]

    init(results: [Result<Int64, Error>]) {
        self.results = results
    }

    func serverTimeUnixMilliseconds(
        from source: any WidgetServerTimeSource,
        timeout: TimeInterval
    ) async throws -> Int64 {
        timeouts.append(timeout)
        guard !results.isEmpty else {
            throw WidgetServerClockError.timedOut
        }
        return try results.removeFirst().get()
    }
}

private struct BootClock: WidgetMonotonicTimeSource {
    let milliseconds: Int64
    let boot: UUID?

    func elapsedMilliseconds() -> Int64 { milliseconds }
    func bootSessionIdentifier() -> UUID? { boot }
}
