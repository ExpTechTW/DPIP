import Foundation
import XCTest

/// Deterministic transport and clocks. Each call opens the real product store
/// and constructs a new coordinator, including calls after simulated reboots.
final class WeatherImageryRetryTests: XCTestCase {
    private static let origin = Date(timeIntervalSince1970: 1_796_639_400)
    private let first = UUID()
    private let second = UUID()

    private struct Transport: SatelliteHTTPTransport, WeatherImageryHTTPTransport {
        let response: @Sendable () async throws -> Never

        func data(for request: URLRequest, maximumBytes: Int, mimeType: String,
                  accountBytes: (@Sendable (Int) throws -> Void)?) async throws -> Data {
            try await response()
        }

        func data(for request: URLRequest, maximumBytes: Int, acceptedMIMETypes: Set<String>,
                  accountBytes: (@Sendable (Int) throws -> Void)?) async throws -> WeatherImageryHTTPBody {
            try await response()
        }
    }

    private struct Product: Sendable {
        let radar: Bool
        let root: URL

        func load() throws -> Data? {
            if radar { return try RadarObservationStore(containerURL: root).loadAttemptState() }
            return try SatelliteObservationStore(containerURL: root).loadAttemptState()
        }

        func write(_ data: Data) throws {
            if radar {
                let writer = try XCTUnwrap(RadarObservationStore(containerURL: root).tryAcquireWriter())
                try writer.writeAttemptState(data)
            } else {
                let writer = try XCTUnwrap(SatelliteObservationStore(containerURL: root).tryAcquireWriter())
                try writer.writeAttemptState(data)
            }
        }

        func writerAvailable() throws -> Bool {
            if radar { return try RadarObservationStore(containerURL: root).tryAcquireWriter() != nil }
            return try SatelliteObservationStore(containerURL: root).tryAcquireWriter() != nil
        }

        func refresh(_ time: WeatherImageryTime, header: String? = nil, date: String? = nil,
                     barrier: (@Sendable () async throws -> Void)? = nil) async -> (requests: Int, wait: Double?) {
            let transport = Transport {
                let error = header.map { WeatherImageryTileError.httpRetryAfter(status: 429, value: $0, responseDate: date) }
                    ?? .httpStatus(429)
                try await barrier?()
                throw error
            }
            let clock = SatelliteRefreshClock(now: { time.effective }, deviceNow: { time.device },
                                              boot: time.boot, trusted: time.trusted, instant: { time.instant })
            if radar {
                let coordinator = RadarRefreshCoordinator(
                    store: RadarObservationStore(containerURL: root), transport: transport, clock: clock
                )
                let result = await coordinator.refresh()
                let schedule = await coordinator.timelineSchedule()
                return (result.diagnostics.requests, schedule.next?.timeIntervalSince(schedule.effective))
            }
            let coordinator = SatelliteRefreshCoordinator(
                store: SatelliteObservationStore(containerURL: root), transport: transport, clock: clock
            )
            let result = await coordinator.refresh()
            let schedule = await coordinator.timelineSchedule()
            return (result.diagnostics.requests, schedule.next?.timeIntervalSince(schedule.effective))
        }
    }

    private func products() -> [Product] {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        addTeardownBlock { try FileManager.default.removeItem(at: root) }
        return [Product(radar: false, root: root), Product(radar: true, root: root)]
    }

    private func time(_ boot: UUID?, _ instant: Double, _ offset: Double, trusted: Bool = false) -> WeatherImageryTime {
        let now = Self.origin.addingTimeInterval(offset)
        return .init(effective: now, device: now, instant: instant, boot: boot, trusted: trusted)
    }

    func testExpiredLocalBackoffDoesNotCompareUptimesAcrossBoots() async throws {
        for old: Double in [0, 1_000] {
            for product in products() {
                let start = await product.refresh(time(first, old, 0))
                XCTAssertEqual(start.wait, 2_400)
                let reboot = await product.refresh(time(second, 100, 14_400))
                XCTAssertEqual(reboot.requests, 1)
                XCTAssertEqual(reboot.wait, 3_600)
                let repeated = await product.refresh(time(second, 100, 14_400))
                XCTAssertEqual(repeated.requests, 0)
            }
        }
    }

    func testSleepAndWallJumpsPreserveElapsedWaitAndExactBoundary() async {
        for jump: Double in [-86_400, -3_600, 3_600, 86_400] {
            for product in products() {
                let start = await product.refresh(time(first, 0, 0), header: "7200")
                XCTAssertEqual(start.wait, 7_200)
                let slept = await product.refresh(time(first, 7_199, jump))
                XCTAssertEqual(slept.wait, 1)
                XCTAssertEqual(slept.requests, 0)
                let due = await product.refresh(time(first, 7_200, jump))
                XCTAssertEqual(due.requests, 1)
            }
        }
    }

    func testRecoveryIsBoundedAndDoesNotRestartWithoutBootIdentity() async throws {
        for product in products() {
            _ = await product.refresh(time(first, 0, 0), header: "7200")
            let recovered = await product.refresh(time(nil, 100, 86_400))
            XCTAssertEqual(recovered.requests, 0)
            XCTAssertEqual(recovered.wait, 3_600)
            let again = await product.refresh(time(nil, 700, -86_400))
            XCTAssertEqual(again.wait, 3_000)
            let due = await product.refresh(time(nil, 3_700, -86_400))
            XCTAssertEqual(due.requests, 1)
        }
    }

    func testRelativeCalibrationBeforeOrAfterReceiptSurvivesLossOfTrust() async {
        for trusted in [false, true] {
            for product in products() {
                _ = await product.refresh(time(first, 0, trusted ? 0 : 86_400, trusted: trusted), header: "7200")
                let calibrated = await product.refresh(time(first, 600, 600, trusted: true))
                XCTAssertEqual(calibrated.wait, 6_600)
                let reboot = await product.refresh(time(second, 1, 86_400))
                XCTAssertEqual(reboot.wait, 3_600)
                let restored = await product.refresh(time(second, 101, 800, trusted: true))
                XCTAssertEqual(restored.wait, 6_400)
                let corrected = await product.refresh(time(second, 201, 4_500, trusted: true))
                XCTAssertEqual(corrected.wait, 6_300)
            }
        }
    }

    func testServerDateSurvivesRebootWithTrustedClock() async {
        for header in ["7200", "Mon, 07 Dec 2026 12:30:00 GMT"] {
            for product in products() {
                let initial = await product.refresh(time(first, 0, 86_400), header: header,
                                                    date: "Mon, 07 Dec 2026 10:30:00 GMT")
                XCTAssertEqual(initial.wait, 7_200)
                let reboot = await product.refresh(time(second, 100, 600, trusted: true))
                XCTAssertEqual(reboot.wait, 6_600)
            }
        }
    }

    func testUnpairedDateDoesNotExpireOnDeviceClockJump() async throws {
        for product in products() {
            let header = "Mon, 07 Dec 2026 12:30:00 GMT"
            let start = await product.refresh(time(first, 0, 0), header: header)
            XCTAssertEqual(start.wait, 7_200)
            let jumped = await product.refresh(time(first, 3_000, 86_400))
            XCTAssertEqual(jumped.wait, 4_200)
            let reboot = await product.refresh(time(second, 100, 86_400))
            XCTAssertEqual(reboot.wait, 3_600)
            let calibrated = await product.refresh(time(second, 200, 6_900, trusted: true))
            XCTAssertEqual(calibrated.wait, 300)
            let state = WeatherImageryAttemptState.read(try product.load())
            XCTAssertEqual(state.serverRetryAt, Self.origin.addingTimeInterval(7_200))
            let due = await product.refresh(time(second, 500, 7_200, trusted: true))
            XCTAssertEqual(due.requests, 1)
        }
    }

    func testExtremeHeadersCannotInvalidateReservation() async {
        for header in ["-1", "0", "NaN", "18446744073709551615", "253402300799", "Wed, 31 Dec 1969 23:59:59 GMT"] {
            for product in products() {
                let start = await product.refresh(time(first, 0, 0, trusted: true), header: header)
                XCTAssertEqual(start.wait, 2_400, header)
                let again = await product.refresh(time(first, 10, 10, trusted: true))
                XCTAssertEqual(again.requests, 0, header)
            }
        }
    }

    func testLegacyWallReservationAndMissingTileSurviveUpgrade() async throws {
        for product in products() {
            let legacy = #"{"nextAttemptAt":818333400,"failures":0,"recordedAt":818332200,"recordedInstant":0,"missing":[42,818333400]}"#
            try product.write(Data(legacy.utf8))
            let result = await product.refresh(time(second, 100, 600))
            XCTAssertEqual(result.wait, 600)
            let state = WeatherImageryAttemptState.read(try product.load())
            XCTAssertEqual(state.missing[42], Self.origin.addingTimeInterval(1_200))
            XCTAssertEqual(state.continuity, second)
        }
    }

    func testInvalidRecordsDoNotPreventAValidReservation() async throws {
        for invalid in ["{", #"{"nextAttemptAt":818333400,"failures":3,"missing":[]}"#,
                        #"{"nextAttemptAt":818333400,"recordedInstant":-1,"failures":0,"missing":[]}"#] {
            for product in products() {
                try product.write(Data(invalid.utf8))
                let result = await product.refresh(time(first, 0, 0))
                XCTAssertEqual(result.requests, 1)
                XCTAssertEqual(result.wait, 2_400)
            }
        }
    }

    func testSameBootAfterLossOfIdentityUsesOnlyOneRecoveryWindow() async {
        for product in products() {
            _ = await product.refresh(time(first, 1, 0), header: "7200")
            let recovery = await product.refresh(time(nil, 100, 100))
            XCTAssertEqual(recovery.wait, 3_600)
            let otherProcess = await product.refresh(time(second, 900, 800))
            XCTAssertEqual(otherProcess.wait, 2_900)
            let finished = await product.refresh(time(second, 3_800, 3_700))
            XCTAssertEqual(finished.requests, 1)
        }
    }

    func testDamagedLocalDateCannotFreezeTheWriter() async throws {
        for product in products() {
            _ = await product.refresh(time(first, 0, 0))
            var damaged = WeatherImageryAttemptState.read(try product.load())
            damaged.nextAttemptAt = Self.origin.addingTimeInterval(1e9)
            damaged.missing[55] = Self.origin.addingTimeInterval(600)
            try product.write(damaged.encoded())
            let retry = await product.refresh(time(first, 600, 600))
            XCTAssertEqual(retry.wait, 3_000)
            let due = await product.refresh(time(first, 3_600, 3_600))
            XCTAssertEqual(due.requests, 1)
        }
    }

    func testTrustedElapsedAcrossRebootAndLegacyLongServerHold() async throws {
        for product in products() {
            _ = await product.refresh(time(first, 0, 0, trusted: true), header: "7200")
            let next = await product.refresh(time(second, 100, 3_000, trusted: true))
            XCTAssertEqual(next.wait, 4_200)
            let legacy = #"{"nextAttemptAt":818339400,"failures":1,"recordedAt":818332200,"recordedInstant":0,"missing":[]}"#
            try product.write(Data(legacy.utf8))
            let recovered = await product.refresh(time(second, 100, 86_400))
            XCTAssertEqual(recovered.wait, 3_600)
            XCTAssertEqual(recovered.requests, 0)
        }
    }

    func testUncalibratedProbeDoesNotDiscardServerDeadlineOrRestartRecovery() async throws {
        for date in [nil, "Mon, 07 Dec 2026 10:30:00 GMT"] {
            for product in products() {
                _ = await product.refresh(time(first, 0, 0), header: "Mon, 07 Dec 2026 14:30:00 GMT", date: date)
                let recovery = await product.refresh(time(second, 100, 100))
                XCTAssertEqual(recovery.wait, 3_600)
                let probe = await product.refresh(time(second, 3_700, 3_700))
                XCTAssertEqual(probe.requests, 1)
                let again = await product.refresh(time(second, 3_800, 3_800))
                XCTAssertEqual(again.wait, 3_500)
                let restored = await product.refresh(time(second, 3_800, 3_800, trusted: true))
                XCTAssertEqual(restored.requests, 0)
                XCTAssertEqual(restored.wait, 10_600)
                let due = await product.refresh(time(second, 14_400, 14_400, trusted: true))
                XCTAssertEqual(due.requests, 1)
            }
        }
    }

    func testLongerUnpairedWaitCannotDisplaceConcurrentServerDateAcrossReboot() throws {
        for reversed in [false, true] {
            var state = WeatherImageryAttemptState()
            let start = time(first, 0, 0)
            XCTAssertTrue(state.reserve(at: start, interval: 1_200))
            var retry = WeatherImageryRetry()
            retry.relative = [(7_200, Self.origin.addingTimeInterval(7_200)), (8_000, nil)]
            if reversed { retry.relative.reverse() }
            _ = state.finish(at: start, retry: retry, cancelled: false, transient: true, first: 2_400, repeated: 3_600)
            let data = try state.encoded()
            for boot in [first, second] {
                var rebuilt = WeatherImageryAttemptState.read(data)
                let sample = time(boot, 600, 600, trusted: true)
                rebuilt.project(at: sample)
                XCTAssertEqual(rebuilt.eligibleAt.timeIntervalSince(sample.effective), boot == first ? 7_400 : 6_600)
            }
        }
    }

    func testCalibrationDuringProbeRestoresLongerDeadline() throws {
        var state = WeatherImageryAttemptState()
        let original = Self.origin.addingTimeInterval(14_400)
        state.deferredDeadline = original
        XCTAssertTrue(state.reserve(at: time(second, 3_700, 3_700), interval: 1_200))
        let shorter = WeatherImageryRetry(absolute: Self.origin.addingTimeInterval(8_000))
        _ = state.finish(at: time(second, 3_701, 3_701, trusted: true), retry: shorter,
                         cancelled: false, transient: true, first: 2_400, repeated: 3_600)
        let saved = WeatherImageryAttemptState.read(try state.encoded())
        XCTAssertEqual(saved.eligibleAt, original)
        XCTAssertEqual(saved.serverRetryAt, original)
    }

    func testLegacyServerDateStartsOnlyOneRecoveryWindow() async throws {
        for product in products() {
            let legacy = #"{"nextAttemptAt":818332200,"failures":0,"missing":[],"serverRetryAt":818346600}"#
            try product.write(Data(legacy.utf8))
            let migrated = await product.refresh(time(first, 0, 0))
            XCTAssertEqual(migrated.wait, 3_600)
            let next = await product.refresh(time(second, 0, 600))
            XCTAssertEqual(next.wait, 3_000)
            let trusted = await product.refresh(time(second, 1, 601, trusted: true))
            XCTAssertEqual(trusted.wait, 13_799)
        }
    }

    func testLaggingResponseDateCannotShortenCalibratedRetryDuration() async {
        for trusted in [false, true] {
            for product in products() {
                _ = await product.refresh(time(first, 0, 0, trusted: trusted), header: "7200",
                                          date: "Mon, 07 Dec 2026 09:30:00 GMT")
                if !trusted {
                    let calibrated = await product.refresh(time(first, 100, 100, trusted: true))
                    XCTAssertEqual(calibrated.wait, 7_100)
                }
                let reboot = await product.refresh(time(second, 100, 600, trusted: true))
                XCTAssertEqual(reboot.wait, 6_600)
            }
        }
    }

    private func waitForRelease(_ product: Product) async throws {
        for _ in 0..<500 {
            if try product.writerAvailable() { return }
            try await Task.sleep(nanoseconds: 2_000_000)
        }
        XCTFail("Writer never released")
    }

    func testReceivedHeaderSurvivesLastCallerCancellationDuringHandoff() async throws {
        for product in products() {
            // Freeze between constructing the error from headers and handing
            // it to the ledger. The writer still owns this response.
            let gate = AsyncStream<CheckedContinuation<Void, Never>>.makeStream()
            let now = time(first, 10, 0)
            let task = Task {
                await product.refresh(now, header: "7200") {
                    await withCheckedContinuation { gate.continuation.yield($0) }
                }
            }
            var iterator = gate.stream.makeAsyncIterator()
            guard let release = await iterator.next() else { return XCTFail("No response") }
            task.cancel()
            _ = await task.value
            XCTAssertFalse(try product.writerAvailable())
            release.resume()
            gate.continuation.finish()
            try await waitForRelease(product)
            let again = await product.refresh(now)
            XCTAssertEqual(again.requests, 0)
            XCTAssertEqual(again.wait, 7_200)
        }
    }

    func testCancelledStreamCannotWriteAfterSuccessorReservation() async throws {
        for product in products() {
            let events = AsyncThrowingStream<Void, Error>.makeStream()
            let started = AsyncStream<Void>.makeStream()
            let now = time(first, 10, 0)
            let task = Task {
                await product.refresh(now, header: "7200") {
                    started.continuation.yield(())
                    var iterator = events.stream.makeAsyncIterator()
                    guard try await iterator.next() != nil else { throw CancellationError() }
                }
            }
            var iterator = started.stream.makeAsyncIterator()
            _ = await iterator.next()
            task.cancel()
            _ = await task.value
            try await waitForRelease(product)
            let successor = await product.refresh(time(first, 1_210, 1_200), header: "4800")
            XCTAssertEqual(successor.requests, 1)
            XCTAssertEqual(successor.wait, 4_800)
            let saved = try XCTUnwrap(product.load())
            events.continuation.finish(throwing: WeatherImageryTileError.httpRetryAfter(status: 429, value: "7200"))
            started.continuation.finish()
            XCTAssertEqual(try product.load(), saved)
        }
    }
}
