import Darwin
import Foundation
import XCTest

final class WeatherWidgetRefreshCoordinatorTests: XCTestCase {
    func testFutureObservationDoesNotPoisonOrdering() async throws {
        for age in [-121, -120] {
            let fixture = try RefreshFixture()
            let target = WidgetLocationTarget.saved(regionCode: "242")
            try fixture.seedObservation(target, age: 1_800)
            let report = await fixture.coordinator(responseAge: age).refresh(target: target, wantsForecast: false)
            XCTAssertEqual(report.observation.outcome, age == -121 ? .failed : .updated)
            XCTAssertEqual(fixture.observation(target)?.observationTime,
                           RefreshFixture.seconds - (age == -121 ? 1_800 : age))
        }
    }

    func testStaleSuccessfulResponsesDoNotTriggerAnotherTransferImmediately() async throws {
        let fixture = try RefreshFixture()
        let target = WidgetLocationTarget.saved(regionCode: "242")
        _ = await fixture.coordinator(responseAge: 2_000).refresh(target: target, wantsForecast: true)
        let next = await fixture.coordinator().refresh(target: target, wantsForecast: true)
        XCTAssertEqual(next.observation.outcome, .backoff)
        XCTAssertEqual(next.forecast.outcome, .backoff)
        XCTAssertEqual(fixture.calls.requests.count, 2)
    }

    func testStalledErrorBodyPreservesRetryAfterAndStopsLoading() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StalledWeatherResponse.self]
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }
        let request = Task { try await ForecastClient(session: session).fetch(regionCode: "242") }
        let started = await eventually { StalledWeatherResponse.events.requests.contains("headers") }
        XCTAssertTrue(started)
        try await Task.sleep(nanoseconds: 100_000_000)
        request.cancel()
        do {
            _ = try await request.value
            XCTFail("Expected a server cooldown")
        } catch WeatherWidgetRetryAfter.seconds(let seconds) {
            XCTAssertEqual(seconds, 3_600)
        } catch {
            XCTFail("Lost Retry-After: \(error)")
        }
        let stopped = await eventually { StalledWeatherResponse.events.requests.contains("stop") }
        XCTAssertTrue(stopped)
    }

    func testWarmAndIndependentProductAdmission() async throws {
        let fixture = try RefreshFixture()
        let target = WidgetLocationTarget.saved(regionCode: "242")
        try fixture.seedObservation(target, age: 30)
        try fixture.seedForecast(target, age: 30)
        let coordinator = fixture.coordinator()

        let warm = await coordinator.refresh(target: target, wantsForecast: true)
        XCTAssertEqual(warm.observation.outcome, .cacheReused)
        XCTAssertEqual(warm.forecast.outcome, .cacheReused)
        XCTAssertEqual(warm.clock.source, .persisted)
        XCTAssertEqual(warm.clock.effective, warm.clock.device)
        XCTAssertEqual(fixture.calls.requests, [])

        try fixture.seedForecast(target, age: 2_000, replace: true)
        let forecast = await coordinator.refresh(target: target, wantsForecast: true)
        XCTAssertEqual(forecast.observation.outcome, .cacheReused)
        XCTAssertEqual(forecast.forecast.eligibility, .stale)
        XCTAssertEqual(forecast.forecast.outcome, .updated)
        XCTAssertEqual(fixture.calls.requests, ["forecast:242"])

        try fixture.seedObservation(target, age: 1_300, replace: true)
        let observation = await coordinator.refresh(target: target, wantsForecast: true)
        XCTAssertEqual(observation.observation.eligibility, .due)
        XCTAssertEqual(observation.observation.outcome, .updated)
        XCTAssertEqual(observation.forecast.outcome, .cacheReused)
        XCTAssertEqual(fixture.calls.requests, ["forecast:242", "observation:25.0"])
        XCTAssertFalse(fixture.calls.requests.contains("clock"))
    }

    func testColdSmallAndExpiredMediumForecast() async throws {
        let fixture = try RefreshFixture()
        let target = WidgetLocationTarget.saved(regionCode: "242")
        let coordinator = fixture.coordinator()
        let small = await coordinator.refresh(target: target, wantsForecast: false)
        XCTAssertEqual(small.observation.eligibility, .missing)
        XCTAssertEqual(small.observation.outcome, .updated)
        XCTAssertEqual(small.forecast.outcome, .notRequested)
        XCTAssertEqual(fixture.calls.requests, ["observation:25.0"])

        try fixture.seedForecast(target, age: 7_500)
        let medium = await coordinator.refresh(target: target, wantsForecast: true)
        XCTAssertEqual(medium.observation.outcome, .cacheReused)
        XCTAssertEqual(medium.forecast.eligibility, .expired)
        XCTAssertEqual(medium.forecast.outcome, .updated)
        XCTAssertEqual(fixture.calls.requests, ["observation:25.0", "forecast:242"])
    }

    func testEquivalentColdConsumersCoalesceAndUseOneGeneration() async throws {
        let fixture = try RefreshFixture()
        let gate = RefreshTestGate()
        let target = WidgetLocationTarget.saved(regionCode: "242")
        let coordinator = fixture.coordinator(transferGate: gate)
        let first = Task { await coordinator.refresh(target: target, wantsForecast: true) }
        let firstJoined = await eventually { await coordinator.transferCounts.waiters == 2 }
        XCTAssertTrue(firstJoined)
        let second = Task { await coordinator.refresh(target: target, wantsForecast: true) }
        let bothJoined = await eventually { await coordinator.transferCounts.waiters == 4 }
        XCTAssertTrue(bothJoined)
        await gate.open()
        let results = await [first.value, second.value]

        XCTAssertEqual(fixture.calls.requests.sorted(), ["forecast:242", "observation:25.0"])
        XCTAssertEqual(results.map { $0.observation.outcome }.filter { $0 == .updated }.count, 1)
        XCTAssertEqual(results.map { $0.forecast.outcome }.filter { $0 == .updated }.count, 1)
        XCTAssertNotNil(fixture.observation(target))
        XCTAssertNotNil(fixture.forecast(target, region: "242"))
        let next = try CurrentWeatherSnapshotStorage(containerURL: fixture.directory).beginWrite(for: .saved(regionCode: "242"))
        XCTAssertEqual(next.generation, 2)
    }

    func testForecastTransportIsSharedAcrossTargetsAndDeletionFencesOne() async throws {
        let fixture = try RefreshFixture()
        let gate = RefreshTestGate()
        let saved = WidgetLocationTarget.saved(regionCode: "242")
        try fixture.seedObservation(saved, age: 30)
        try fixture.seedObservation(.currentLocation, age: 30)
        let coordinator = fixture.coordinator(transferGate: gate)
        let first = Task { await coordinator.refresh(target: saved, wantsForecast: true) }
        let second = Task { await coordinator.refresh(target: .currentLocation, wantsForecast: true) }
        let joined = await eventually { await coordinator.transferCounts.waiters == 2 }
        XCTAssertTrue(joined)
        try CurrentWeatherSnapshotStorage(containerURL: fixture.directory).remove(for: .saved(regionCode: "242"))
        try fixture.seedObservation(saved, age: 5)
        await gate.open()
        let savedResult = await first.value
        let currentResult = await second.value

        XCTAssertNotEqual(savedResult.forecast.outcome, .updated)
        XCTAssertEqual(currentResult.forecast.outcome, .updated)
        XCTAssertEqual(fixture.calls.requests.sorted(), ["forecast:242", "location"])
        XCTAssertNil(fixture.forecast(saved, region: "242"))
        XCTAssertNotNil(fixture.forecast(.currentLocation, region: "242"))
    }

    func testBothDirectionsOfPartialSuccessAndRetryAfterRecreation() async throws {
        let target = WidgetLocationTarget.saved(regionCode: "242")

        let observationFails = try RefreshFixture()
        try observationFails.seedObservation(target, age: 2_000)
        let obs = await observationFails.coordinator(observationError: URLError(.notConnectedToInternet))
            .refresh(target: target, wantsForecast: true)
        XCTAssertEqual(obs.observation.eligibility, .stale)
        XCTAssertEqual(obs.observation.outcome, .failed)
        XCTAssertEqual(obs.forecast.outcome, .updated)
        XCTAssertEqual(observationFails.observation(target)?.observationTime, RefreshFixture.seconds - 2_000)
        let recreated = await observationFails.coordinator().refresh(target: target, wantsForecast: true)
        XCTAssertEqual(recreated.observation.outcome, .backoff)
        XCTAssertEqual(recreated.forecast.outcome, .cacheReused)
        XCTAssertEqual(observationFails.calls.requests.sorted(), ["forecast:242", "observation:25.0"])

        let forecastFails = try RefreshFixture()
        try forecastFails.seedForecast(target, age: 2_000)
        let forecast = await forecastFails.coordinator(forecastError: URLError(.timedOut))
            .refresh(target: target, wantsForecast: true)
        XCTAssertEqual(forecast.observation.outcome, .updated)
        XCTAssertEqual(forecast.forecast.outcome, .failed)
        XCTAssertEqual(forecastFails.forecast(target, region: "242")?.updateTime,
                       Int64(RefreshFixture.seconds - 2_000) * 1_000)
        let second = await forecastFails.coordinator().refresh(target: target, wantsForecast: true)
        XCTAssertEqual(second.observation.outcome, .cacheReused)
        XCTAssertEqual(second.forecast.outcome, .backoff)
        XCTAssertEqual(forecastFails.calls.requests.sorted(), ["forecast:242", "observation:25.0"])
    }

    func testForecastPublishesBeforeUncooperativeObservationAndDeadlinePreservesIt() async throws {
        let fixture = try RefreshFixture()
        try fixture.seedObservation(.currentLocation, age: 2_000)
        let flight = RefreshTestGate()
        let deadline = RefreshTestGate()
        let coordinator = fixture.coordinator(observationGate: flight, deadline: deadline)
        let task = Task { await coordinator.refresh(target: .currentLocation, wantsForecast: true) }
        let published = await eventually { fixture.forecast(.currentLocation, region: "242") != nil }
        XCTAssertTrue(published)
        fixture.time.advance(milliseconds: 12_000)
        await deadline.open()
        let expired = await task.value
        XCTAssertEqual(expired.observation.outcome, .cancelled)
        XCTAssertEqual(expired.forecast.outcome, .updated)
        let stillActive = await coordinator.transferCounts.active
        XCTAssertEqual(stillActive, 1)

        await flight.open()
        let drained = await eventually { await coordinator.transferCounts.active == 0 }
        XCTAssertTrue(drained)
        XCTAssertEqual(fixture.observation(.currentLocation)?.observationTime, RefreshFixture.seconds - 2_000)
    }

    func testRetryAfterSurvivesDeadlineBoundary() async throws {
        let fixture = try RefreshFixture()
        let deadline = RefreshTestGate()
        let flight = RefreshTestGate()
        let target = WidgetLocationTarget.saved(regionCode: "242")
        let coordinator = fixture.coordinator(observationGate: flight, deadline: deadline,
                                              observationError: WeatherWidgetRetryAfter.seconds(1_800))
        let task = Task { await coordinator.refresh(target: target, wantsForecast: false) }
        let started = await eventually { fixture.calls.requests.contains("observation:25.0") }
        XCTAssertTrue(started)
        fixture.time.advance(milliseconds: 12_000)
        await deadline.open()
        let expired = await task.value
        XCTAssertEqual(expired.observation.outcome, .cancelled)
        await flight.open()
        let drained = await eventually { await coordinator.transferCounts.active == 0 }
        XCTAssertTrue(drained)
        let after = await fixture.coordinator().refresh(target: target, wantsForecast: false)
        XCTAssertEqual(after.observation.outcome, .backoff)
        let date = try XCTUnwrap(after.observation.nextEligible)
        XCTAssertEqual(date.timeIntervalSince1970, Double(RefreshFixture.seconds + 1_812), accuracy: 0.002)
        XCTAssertNil(fixture.observation(target))
        XCTAssertEqual(fixture.calls.requests, ["observation:25.0"])
    }

    func testPersistentAdmissionAcrossWallChangesBootAndCorruption() throws {
        let fixture = try RefreshFixture()
        let url = try ForecastClient().makeURL(regionCode: "242")
        let clock = fixture.time
        let sameBoot = RefreshFixtureTime(boot: clock.bootSessionIdentifier())
        let retry = WeatherWidgetRetryStore(containerURL: fixture.directory, retryInterval: 1_200, clock: clock)
        XCTAssertEqual(retry.failed(url, retryAfter: 2_000_000), 2_000_000)
        sameBoot.advance(milliseconds: 30_000, wallChange: 86_400_000)
        let restored = WeatherWidgetRetryStore(containerURL: fixture.directory, retryInterval: 1_200, clock: sameBoot)
        XCTAssertEqual(restored.remaining(for: url), 1_970_000)
        sameBoot.advance(milliseconds: 30_000, wallChange: -2 * 86_400_000)
        XCTAssertEqual(restored.remaining(for: url), 1_940_000)

        let rebooted = WeatherWidgetRetryStore(containerURL: fixture.directory, retryInterval: 1_200,
                                               clock: RefreshFixtureTime(boot: UUID()))
        XCTAssertEqual(rebooted.remaining(for: url), 2_000_000)
        let noBoot = RefreshFixtureTime(boot: nil)
        let unidentified = WeatherWidgetRetryStore(containerURL: fixture.directory, retryInterval: 1_200, clock: noBoot)
        XCTAssertEqual(unidentified.remaining(for: url), 2_000_000)
        noBoot.advance(milliseconds: 2_000_001)
        XCTAssertEqual(unidentified.remaining(for: url), 0)

        let file = fixture.directory.appendingPathComponent("WidgetSnapshots/weather-retry.json")
        try Data("invalid".utf8).write(to: file)
        let recovered = WeatherWidgetRetryStore(containerURL: fixture.directory, retryInterval: 1_200, clock: noBoot)
        XCTAssertEqual(recovered.remaining(for: url), 1_200_000)
        noBoot.advance(milliseconds: 1_200_000)
        XCTAssertEqual(recovered.remaining(for: url), 0)
    }

    func testExhaustedCancelledWorkersKeepPermitsUntilTheyDrain() async {
        let flights = WeatherWidgetFlights<Int, Int>(activeLimit: 4, pendingLimit: 24)
        let gate = RefreshTestGate()
        let calls = RefreshCalls()
        let authorization = WidgetPublicationAuthorization(budgetNanoseconds: 12_000_000_000)
        let workers = (0..<4).map { index in
            Task {
                await flights.value(for: index, authorization: authorization) {
                    calls.append("active")
                    await gate.wait()
                    return index
                }
            }
        }
        let full = await eventually { calls.requests.count == 4 }
        XCTAssertTrue(full)
        for worker in workers { worker.cancel() }
        for worker in workers { _ = await worker.value }
        let rejected = await flights.value(for: 4, authorization: authorization) { 4 }
        XCTAssertNil(rejected)
        let saturated = await flights.counts
        XCTAssertEqual(saturated.active, 4)
        XCTAssertEqual(saturated.pending + saturated.waiters, 0)
        await gate.open()
        let drained = await eventually { await flights.counts.active == 0 }
        XCTAssertTrue(drained)
        let recovered = await flights.value(for: 4, authorization: authorization) { 4 }
        XCTAssertEqual(recovered, 4)
    }

    func testTemporaryLossOfBootIDDoesNotRenewCooldown() throws {
        let fixture = try RefreshFixture()
        let url = try ForecastClient().makeURL(regionCode: "242")
        let boot = UUID()
        let first = WeatherWidgetRetryStore(containerURL: fixture.directory, retryInterval: 1_200,
                                            clock: RefreshFixtureTime(boot: nil))
        XCTAssertEqual(first.failed(url), 1_200_000)
        for (index, value) in [boot, nil, boot, nil].enumerated() {
            let clock = RefreshFixtureTime(boot: value)
            clock.advance(milliseconds: Int64(index + 1) * 300_000)
            let retry = WeatherWidgetRetryStore(containerURL: fixture.directory, retryInterval: 1_200, clock: clock)
            XCTAssertEqual(retry.remaining(for: url), Int64(3 - index) * 300_000)
        }
    }

    func testMissingBootIdentifierOnlyCreditsProvableMinimumElapsedTime() throws {
        let fixture = try RefreshFixture()
        let url = try ForecastClient().makeURL(regionCode: "242")
        let old = RefreshFixtureTime(boot: nil)
        let receipt = WeatherWidgetRetryStore(containerURL: fixture.directory, retryInterval: 1_200, clock: old)
        XCTAssertEqual(receipt.failed(url), 1_200_000)
        // A new boot with a greater uptime is indistinguishable from the
        // original boot. Even after reboot at least 300s have elapsed.
        let later = RefreshFixtureTime(boot: nil)
        later.advance(milliseconds: 100_000, wallChange: 8_640_000_000)
        for _ in 0..<3 {
            let store = WeatherWidgetRetryStore(containerURL: fixture.directory, retryInterval: 1_200, clock: later)
            XCTAssertEqual(store.remaining(for: url), 1_100_000)
        }
        later.advance(milliseconds: 1_100_000, wallChange: -17_280_000_000)
        XCTAssertEqual(WeatherWidgetRetryStore(containerURL: fixture.directory, retryInterval: 1_200,
                                              clock: later).remaining(for: url), 0)
    }

    func testUnreferencedAbsoluteRetryRechecksCalibrationAndHasFiniteFallback() throws {
        for corrected in [true, false] {
            let fixture = try RefreshFixture()
            let url = try ForecastClient().makeURL(regionCode: "242")
            let store = WeatherWidgetRetryStore(containerURL: fixture.directory, retryInterval: 1_200, clock: fixture.time)
            let device = WidgetClockSample(effectiveUnixMilliseconds: 1_000, deviceUnixMilliseconds: 1_000, source: .device)
            let date = fixture.time.now().addingTimeInterval(3_600)
            XCTAssertEqual(store.failed(url, instruction: .date(date, serverDate: nil), sample: device), 86_400_000)
            let restored = WeatherWidgetRetryStore(containerURL: fixture.directory, retryInterval: 1_200, clock: fixture.time)
            fixture.time.advance(milliseconds: 300_000)
            let correctedTime = WidgetClockSample(effectiveUnixMilliseconds: Int64(RefreshFixture.seconds + 300) * 1_000,
                                                  deviceUnixMilliseconds: 1_000, source: .persisted)
            let remaining = restored.remaining(for: url, sample: corrected ? correctedTime : device)
            XCTAssertEqual(remaining, corrected ? 3_300_000 : 86_100_000)
            fixture.time.advance(milliseconds: remaining)
            XCTAssertEqual(restored.remaining(for: url), 0)
        }
    }

    func testPermitFIFOQueuedCancellationAndNonCooperativeLastWaiter() async {
        let flights = WeatherWidgetFlights<String, Int>(activeLimit: 1, pendingLimit: 2)
        let gate = RefreshTestGate()
        let calls = RefreshCalls()
        let authorized = WidgetPublicationAuthorization(budgetNanoseconds: 12_000_000_000)
        let first = Task {
            await flights.value(for: "first", authorization: authorized) {
                calls.append("first")
                await gate.wait()
                return 1
            }
        }
        let firstStarted = await eventually { calls.requests == ["first"] }
        XCTAssertTrue(firstStarted)
        let sibling = Task { await flights.value(for: "first", authorization: authorized) { 99 } }
        let joined = await eventually { await flights.counts.waiters == 2 }
        XCTAssertTrue(joined)
        first.cancel()
        let firstValue = await first.value
        XCTAssertNil(firstValue)
        let waiting = Task { await flights.value(for: "cancel", authorization: authorized) { 99 } }
        let queued = await eventually { await flights.counts.pending == 1 }
        XCTAssertTrue(queued)
        let next = Task {
            await flights.value(for: "next", authorization: authorized) {
                calls.append("next")
                return 2
            }
        }
        let full = await eventually { await flights.counts.pending == 2 }
        XCTAssertTrue(full)
        let overflow = await flights.value(for: "overflow", authorization: authorized) { 99 }
        XCTAssertNil(overflow)
        waiting.cancel()
        let waitingValue = await waiting.value
        XCTAssertNil(waitingValue)
        sibling.cancel()
        let siblingValue = await sibling.value
        XCTAssertNil(siblingValue)
        let snapshot = await flights.counts
        XCTAssertEqual(snapshot.active, 1)
        XCTAssertEqual(snapshot.pending, 1)
        XCTAssertEqual(calls.requests, ["first"])

        await gate.open()
        let nextValue = await next.value
        XCTAssertEqual(nextValue, 2)
        XCTAssertEqual(calls.requests, ["first", "next"])
        let empty = await flights.counts
        XCTAssertEqual(empty.active + empty.pending + empty.waiters, 0)
    }

    func testClosedWaiterLeaseCannotAdmitTransferAfterCheckingHold() async {
        let flights = WeatherWidgetFlights<String, Int>(activeLimit: 1, pendingLimit: 1)
        let lease = WidgetPublicationAuthorization(budgetNanoseconds: 12_000_000_000)
        let child = lease.child()
        let calls = RefreshCalls()
        let result = await flights.value(for: "observation", authorization: child, prepareAdmission: {
            {
                child.revoke()
                return nil
            }
        }) {
            calls.append("fetch")
            return 1
        }
        XCTAssertNil(result)
        XCTAssertEqual(calls.requests, [])
        XCTAssertTrue(lease.isEligible)
    }

    func testExpiredQueuedFlightNeverStarts() async {
        let flights = WeatherWidgetFlights<String, Int>(activeLimit: 1, pendingLimit: 1)
        let gate = RefreshTestGate()
        let clock = RefreshFixtureTime()
        let active = WidgetPublicationAuthorization(budgetNanoseconds: 12_000_000_000)
        let queued = WidgetPublicationAuthorization(budgetNanoseconds: 1_000_000_000,
            now: { UInt64(clock.elapsedMilliseconds()) * 1_000_000 })
        let calls = RefreshCalls()
        let first = Task {
            await flights.value(for: "active", authorization: active) {
                await gate.wait()
                return 1
            }
        }
        let occupied = await eventually { await flights.counts.active == 1 }
        XCTAssertTrue(occupied)
        let second = Task {
            await flights.value(for: "queued", authorization: queued) {
                calls.append("queued")
                return 2
            }
        }
        let pending = await eventually { await flights.counts.pending == 1 }
        XCTAssertTrue(pending)
        clock.advance(milliseconds: 1_000)
        await gate.open()
        _ = await first.value
        let result = await second.value
        XCTAssertNil(result)
        XCTAssertEqual(calls.requests, [])
        let counts = await flights.counts
        XCTAssertEqual(counts.active + counts.pending, 0)
    }

    func testRevocationWhileQueuedRequiresAnIndependentSavedSubscriber() async throws {
        for share in [false, true] {
            let fixture = try RefreshFixture()
            let gate = RefreshTestGate()
            try fixture.seedObservation(.currentLocation, age: 2_000)
            let coordinator = fixture.coordinator(transferGate: gate, activeTransfers: 1)
            let blocker = Task { await coordinator.refresh(target: .saved(regionCode: "433"), wantsForecast: false) }
            let started = await eventually { fixture.calls.requests == ["observation:24.0"] }
            XCTAssertTrue(started)
            let current = Task { await coordinator.refresh(target: .currentLocation, wantsForecast: false) }
            let queued = await eventually { await coordinator.transferCounts.pending == 1 }
            XCTAssertTrue(queued)
            let saved = Task {
                if share { _ = await coordinator.refresh(target: .saved(regionCode: "242"), wantsForecast: false) }
            }
            if share {
                let joined = await eventually { await coordinator.transferCounts.waiters == 3 }
                XCTAssertTrue(joined)
            }
            fixture.calls.append("revoked")
            await gate.open()
            _ = await blocker.value
            _ = await current.value
            await saved.value
            XCTAssertEqual(fixture.calls.requests.contains("observation:25.0"), share)
            XCTAssertNil(try fixture.forecastPublicationForCurrent())
            XCTAssertEqual(fixture.observation(.currentLocation)?.observationTime, RefreshFixture.seconds - 2_000)
            XCTAssertEqual(fixture.observation(.saved(regionCode: "242")) != nil, share)
        }
    }

    func testForecastClearDoesNotSupersedeAnInFlightObservation() async throws {
        let fixture = try RefreshFixture()
        let gate = RefreshTestGate()
        let coordinator = fixture.coordinator(transferGate: gate)
        let target = WidgetLocationTarget.saved(regionCode: "242")
        let first = Task { await coordinator.refresh(target: target, wantsForecast: false) }
        let ready = await eventually { fixture.calls.requests.count == 1 }
        XCTAssertTrue(ready)
        try ForecastSnapshotLocation.removeAll(in: fixture.directory)
        let second = Task { await coordinator.refresh(target: target, wantsForecast: false) }
        let joined = await eventually { await coordinator.transferCounts.waiters == 2 }
        XCTAssertTrue(joined)
        await gate.open()
        _ = await first.value
        _ = await second.value
        XCTAssertNotNil(fixture.observation(target))
        XCTAssertEqual(fixture.calls.requests, ["observation:25.0"])
    }

    func testClearDuringFinalCacheReadFencesPresentation() async throws {
        for forecastOnly in [false, true] {
            let fixture = try RefreshFixture()
            let target = WidgetLocationTarget.saved(regionCode: "242")
            try fixture.seedObservation(target, age: 10)
            try fixture.seedForecast(target, age: 10)
            let planner = DPIPWidgetTimelinePlanner(staleAfter: 1_800, refreshInterval: 1_200,
                loadSnapshot: { fixture.observation($0) }, loadForecast: { target, region, _ in
                    let candidate = fixture.forecast(target, region: region)
                    do {
                        if forecastOnly { try ForecastSnapshotLocation.removeAll(in: fixture.directory) }
                        else { try CurrentWeatherSnapshotStorage(containerURL: fixture.directory).removeAll() }
                    } catch { XCTFail("Clear failed: \(error)") }
                    return candidate
                }, now: { fixture.time.now() }, coordinator: fixture.coordinator())
            let plan = await planner.plan(for: target, family: .systemMedium)
            XCTAssertEqual(plan.snapshot != nil, forecastOnly)
            XCTAssertNil(plan.forecast)
        }
    }

    func testCrossTargetSubscriberRetainsForecastWhileWaitingForObservation() async throws {
        let fixture = try RefreshFixture()
        let gate = RefreshTestGate()
        let observation = RefreshTestGate()
        let saved = WidgetLocationTarget.saved(regionCode: "242")
        try fixture.seedObservation(saved, age: 30)
        let coordinator = fixture.coordinator(transferGate: gate, observationGate: observation)
        let owner = Task { await coordinator.refresh(target: saved, wantsForecast: true) }
        let ready = await eventually { fixture.calls.requests == ["forecast:242"] }
        XCTAssertTrue(ready)
        let current = Task { await coordinator.refresh(target: .currentLocation, wantsForecast: true) }
        let sharing = await eventually { await coordinator.transferCounts.waiters == 3 }
        XCTAssertTrue(sharing)
        await gate.open()
        _ = await owner.value
        let late = Task { await coordinator.refresh(target: .currentLocation, wantsForecast: true) }
        let joined = await eventually { await coordinator.transferCounts.waiters == 2 }
        XCTAssertTrue(joined)
        await observation.open()
        _ = await current.value
        _ = await late.value
        XCTAssertEqual(fixture.calls.requests.filter { $0 == "forecast:242" }.count, 1)
        XCTAssertNotNil(fixture.forecast(.currentLocation, region: "242"))
    }

    func testNewSubscriberCannotAdoptTransferStartedBeforeClear() async throws {
        let fixture = try RefreshFixture()
        let gate = RefreshTestGate()
        let coordinator = fixture.coordinator(transferGate: gate)
        let target = WidgetLocationTarget.saved(regionCode: "242")
        let first = Task { await coordinator.refresh(target: target, wantsForecast: true) }
        let started = await eventually { fixture.calls.requests.count == 2 }
        XCTAssertTrue(started)
        try CurrentWeatherSnapshotStorage(containerURL: fixture.directory).removeAll()
        let second = Task {
            let result = await coordinator.refresh(target: target, wantsForecast: true)
            fixture.calls.append("second completed")
            return result
        }
        let rejected = await eventually { fixture.calls.requests.contains("second completed") }
        XCTAssertTrue(rejected)
        await gate.open()
        _ = await first.value
        let result = await second.value
        XCTAssertEqual(result.observation.outcome, .busy)
        XCTAssertNil(fixture.observation(target))
        XCTAssertNil(fixture.forecast(target, region: "242"))
    }

    func testLateSubscriberReusesForecastWhileColdObservationIsPending() async throws {
        let fixture = try RefreshFixture()
        let gate = RefreshTestGate()
        let coordinator = fixture.coordinator(observationGate: gate)
        let target = WidgetLocationTarget.saved(regionCode: "242")
        let first = Task { await coordinator.refresh(target: target, wantsForecast: true) }
        let ready = await eventually {
            let counts = await coordinator.transferCounts
            return fixture.calls.requests.count == 2 && counts.active == 1
        }
        XCTAssertTrue(ready)
        let second = Task { await coordinator.refresh(target: target, wantsForecast: true) }
        let joined = await eventually { await coordinator.transferCounts.waiters == 2 }
        XCTAssertTrue(joined)
        await gate.open()
        _ = await first.value
        _ = await second.value
        XCTAssertEqual(fixture.calls.requests.sorted(), ["forecast:242", "observation:25.0"])
        XCTAssertNotNil(fixture.forecast(target, region: "242"))
    }

    func testColdObservationHoldAvoidsRepeatedUnpublishableForecasts() async throws {
        let fixture = try RefreshFixture()
        let target = WidgetLocationTarget.saved(regionCode: "242")
        let coordinator = fixture.coordinator(observationError: WeatherWidgetRetryAfter.seconds(3_600))
        _ = await coordinator.refresh(target: target, wantsForecast: true)
        let before = fixture.calls.requests
        for _ in 0..<3 {
            let result = await coordinator.refresh(target: target, wantsForecast: true)
            let report = await coordinator.revalidated(result, target: target, observation: nil, forecast: nil)
            XCTAssertEqual(report.forecast.outcome, .backoff)
            XCTAssertEqual(report.forecast.nextEligible, fixture.time.now().addingTimeInterval(3_600))
        }
        XCTAssertEqual(fixture.calls.requests, before)
    }

    func testLongHoldAllowsMovingAndReprojectsForNewTownship() async throws {
        let fixture = try RefreshFixture()
        try fixture.seedObservation(.currentLocation, age: 2_000)
        let a = fixture.coordinator(observationError: WeatherWidgetRetryAfter.seconds(86_400))
        _ = await a.refresh(target: .currentLocation, wantsForecast: false)
        _ = await a.refresh(target: .currentLocation, wantsForecast: false)
        XCTAssertEqual(fixture.calls.requests, ["location", "observation:25.0"])
        fixture.time.advance(milliseconds: 1_200_000)
        let b = fixture.coordinator(observationError: WeatherWidgetRetryAfter.seconds(3_600), region: "433")
        let result = await b.refresh(target: .currentLocation, wantsForecast: false)
        let cached = fixture.observation(.currentLocation)
        let report = await b.revalidated(result, target: .currentLocation, observation: cached, forecast: nil)
        XCTAssertEqual(cached?.regionCode, "242")
        XCTAssertEqual(fixture.calls.requests, ["location", "observation:25.0", "location", "observation:24.0"])
        XCTAssertEqual(report.observation.nextEligible, fixture.time.now().addingTimeInterval(3_600))
    }

    func testSlowCalibrationLeavesPublicationTimeForForecastOnly() async throws {
        let fixture = try RefreshFixture()
        let gate = RefreshTestGate()
        let target = WidgetLocationTarget.saved(regionCode: "242")
        try fixture.seedObservation(target, age: 30)
        try FileManager.default.removeItem(at: fixture.directory.appendingPathComponent("WidgetSnapshots/server-clock.json"))
        let coordinator = fixture.coordinator(clockSource: SlowCalibration(gate: gate), budget: 800_000_000)
        let result = await coordinator.refresh(target: target, wantsForecast: true)
        await gate.open()
        XCTAssertEqual(result.forecast.outcome, .updated)
        XCTAssertEqual(result.clock.source, .device)
        XCTAssertEqual(fixture.calls.requests, ["forecast:242"])
    }

    func testCancelledProviderLeavesSiblingEligible() async throws {
        let fixture = try RefreshFixture()
        let target = WidgetLocationTarget.saved(regionCode: "242")
        let gate = RefreshTestGate()
        let coordinator = fixture.coordinator(transferGate: gate)
        let first = Task { await coordinator.refresh(target: target, wantsForecast: false) }
        let second = Task { await coordinator.refresh(target: target, wantsForecast: false) }
        let joined = await eventually { await coordinator.transferCounts.waiters == 2 }
        XCTAssertTrue(joined)
        first.cancel()
        let cancelled = await first.value
        XCTAssertEqual(cancelled.observation.outcome, .cancelled)
        await gate.open()
        let successful = await second.value
        XCTAssertEqual(successful.observation.outcome, .updated)
        XCTAssertEqual(fixture.calls.requests, ["observation:25.0"])
    }

    func testOutOfOrderProductsAreSuperseded() async throws {
        let fixture = try RefreshFixture()
        let target = WidgetLocationTarget.saved(regionCode: "242")
        try fixture.seedObservation(target, age: 2_000)
        try fixture.seedForecast(target, age: 2_000)
        let coordinator = fixture.coordinator(responseAge: 3_000)
        let result = await coordinator.refresh(target: target, wantsForecast: true)
        XCTAssertEqual(result.observation.outcome, .superseded)
        XCTAssertEqual(result.forecast.outcome, .superseded)
        XCTAssertEqual(fixture.observation(target)?.observationTime, RefreshFixture.seconds - 2_000)
        XCTAssertEqual(fixture.forecast(target, region: "242")?.updateTime,
                       Int64(RefreshFixture.seconds - 2_000) * 1_000)
    }

    func testPermissionRevocationAndTemporaryLocationFailureDiffer() async throws {
        let denied = try RefreshFixture()
        try denied.seedObservation(.currentLocation, age: 2_000)
        let blocked = await denied.coordinator(locationAllowed: false)
            .refresh(target: .currentLocation, wantsForecast: true)
        XCTAssertEqual(blocked.observation.outcome, .invalidated)
        XCTAssertEqual(blocked.forecast.outcome, .invalidated)
        XCTAssertEqual(denied.calls.requests, [])
        XCTAssertNil(try denied.forecastPublicationForCurrent())
        XCTAssertNotNil(denied.observation(.currentLocation))

        let temporary = try RefreshFixture()
        try temporary.seedObservation(.currentLocation, age: 2_000)
        let fallback = await temporary.coordinator(locationResult: .timedOut)
            .refresh(target: .currentLocation, wantsForecast: true)
        XCTAssertEqual(fallback.observation.outcome, .unavailable)
        XCTAssertEqual(fallback.forecast.outcome, .updated)
        XCTAssertEqual(temporary.calls.requests.sorted(), ["forecast:242", "location"])
    }

    func testDeniedLocationLockContentionRecoversOnTimelineFloor() async throws {
        let fixture = try RefreshFixture()
        try fixture.seedObservation(.currentLocation, age: 100)
        let fence = WeatherPublicationFence(containerURL: fixture.directory)
        let lease = WidgetPublicationAuthorization(budgetNanoseconds: 12_000_000_000)
        let storage = CurrentWeatherSnapshotStorage(containerURL: fixture.directory)
        let token = try storage.beginWrite(for: .currentLocation, authorization: lease)
        try storage.recordCurrentLocation("242", using: token, authorization: lease)
        let before = try fence.refreshIdentity(for: .currentLocation)
        let fd = open(fence.directory.appendingPathComponent("weather-publication.lock").path, O_RDWR)
        XCTAssertGreaterThanOrEqual(fd, 0)
        defer { close(fd) }
        let blocked = fixture.coordinator(locationAllowed: false, checkPermission: {
            XCTAssertEqual(flock(fd, LOCK_EX | LOCK_NB), 0)
        })
        let report = await blocked.refresh(target: .currentLocation, wantsForecast: true)
        XCTAssertEqual(flock(fd, LOCK_UN), 0)
        XCTAssertEqual(report.observation.outcome, .failed)
        XCTAssertEqual(report.forecast.outcome, .failed)
        XCTAssertEqual(report.locationRevocation, .failed)
        XCTAssertEqual(try fence.refreshIdentity(for: .currentLocation), before)
        let current = fixture.observation(.currentLocation)
        XCTAssertNotNil(current)

        // Also reproject after a device wall-clock correction.
        fixture.time.advance(milliseconds: 1_000, wallChange: 3_600_000)
        let revalidated = await blocked.revalidated(report, target: .currentLocation, observation: current, forecast: nil)
        let retryDate = revalidated.clock.device.addingTimeInterval(300)
        XCTAssertEqual(revalidated.observation.nextEligible, retryDate)
        XCTAssertEqual(revalidated.forecast.nextEligible, retryDate)
        XCTAssertEqual(DPIPWidgetTimelinePlanner.reloadDate(for: revalidated, interval: 1_200), retryDate)

        let recovered = fixture.coordinator(locationAllowed: false)
        let result = await recovered.refresh(target: .currentLocation, wantsForecast: true)
        XCTAssertEqual(result.observation.outcome, .invalidated)
        XCTAssertEqual(result.forecast.outcome, .invalidated)
        XCTAssertNil(try fence.refreshIdentity(for: .currentLocation).locationRegion)
        XCTAssertNil(try fixture.forecastPublicationForCurrent())
        XCTAssertNotNil(fixture.observation(.currentLocation))
        XCTAssertEqual(result.locationRevocation, .persisted)
        let repeated = await recovered.refresh(target: .currentLocation, wantsForecast: true)
        XCTAssertEqual(repeated.locationRevocation, .alreadyInvalidated)
        let oldData = try CurrentWeatherWidgetTestFixtures.cachedData(
            at: .currentLocation, containerURL: fixture.directory
        )
        XCTAssertThrowsError(try storage.replace(oldData, using: token, authorization: lease))
        XCTAssertEqual(fixture.calls.requests, [])
    }

    func testUnavailableFixReportsPersistenceFailureAfterObtainingToken() async throws {
        let fixture = try RefreshFixture()
        try fixture.seedObservation(.currentLocation, age: 2_000)
        let fence = WeatherPublicationFence(containerURL: fixture.directory)
        let before = try fence.refreshIdentity(for: .currentLocation)
        defer { chmod(fence.directory.path, 0o700) }
        let coordinator = fixture.coordinator(locationResult: .unavailable, onAcquireLocation: {
            XCTAssertEqual(chmod(fence.directory.path, 0o500), 0)
        })
        let result = await coordinator.refresh(target: .currentLocation, wantsForecast: true)
        XCTAssertEqual(chmod(fence.directory.path, 0o700), 0)
        XCTAssertEqual(result.observation.outcome, .failed)
        XCTAssertEqual(result.forecast.outcome, .failed)
        XCTAssertEqual(try fence.refreshIdentity(for: .currentLocation), before)
        XCTAssertEqual(fixture.calls.requests, ["location"])

        let recovered = await fixture.coordinator(locationResult: .unavailable)
            .refresh(target: .currentLocation, wantsForecast: true)
        XCTAssertEqual(recovered.observation.outcome, .invalidated)
        XCTAssertEqual(recovered.forecast.outcome, .invalidated)
        XCTAssertNotEqual(try fence.refreshIdentity(for: .currentLocation), before)
        XCTAssertNotNil(fixture.observation(.currentLocation))
        XCTAssertEqual(fixture.calls.requests, ["location", "location"])
    }

    func testDifferentLocationRequestsDoNotShareObservation() async throws {
        let fixture = try RefreshFixture()
        let coordinator = fixture.coordinator()
        async let first = coordinator.refresh(target: .saved(regionCode: "242"), wantsForecast: true)
        async let second = coordinator.refresh(target: .saved(regionCode: "433"), wantsForecast: true)
        let results = await [first, second]
        XCTAssertEqual(results.map { $0.observation.outcome }, [.updated, .updated])
        XCTAssertEqual(results.map { $0.forecast.outcome }, [.updated, .updated])
        XCTAssertEqual(fixture.calls.requests.sorted(),
                       ["forecast:242", "forecast:433", "observation:24.0", "observation:25.0"])
    }

    func testRecoveryUsesBothProductsAndBoundsInvalidEligibility() {
        let sample = WidgetClockSample(effectiveUnixMilliseconds: 100_000, deviceUnixMilliseconds: 300_000,
                                       source: .persisted)
        var report = WeatherWidgetRefreshReport(clock: sample)
        let now = sample.device
        report.observation.nextEligible = now.addingTimeInterval(1_100)
        report.forecast.nextEligible = now.addingTimeInterval(500)
        XCTAssertEqual(DPIPWidgetTimelinePlanner.reloadDate(for: report, interval: 1_200), now.addingTimeInterval(500))
        for outcome: WeatherWidgetProductOutcome in [.busy, .cancelled, .unavailable, .superseded] {
            report.forecast.outcome = outcome
            for date: Date? in [nil, now, now.addingTimeInterval(-100), Date(timeIntervalSince1970: .nan)] {
                report.forecast.nextEligible = date
                XCTAssertEqual(DPIPWidgetTimelinePlanner.reloadDate(for: report, interval: 1_200),
                               now.addingTimeInterval(300))
                XCTAssertEqual(DPIPWidgetTimelinePlanner.reloadDate(for: report, interval: 60),
                               now.addingTimeInterval(60))
            }
        }
        report.forecast.eligibility = .notRequested
        XCTAssertEqual(DPIPWidgetTimelinePlanner.reloadDate(for: report, interval: 1_200), now.addingTimeInterval(1_100))
        report.observation.nextEligible = .distantFuture
        XCTAssertEqual(DPIPWidgetTimelinePlanner.reloadDate(for: report, interval: 1_200), now.addingTimeInterval(3_600))
    }

    func testCacheReadWallCorrectionReprojectsRetryAndExpiryWithoutNetwork() async throws {
        for change: Int64 in [-86_400_000, 86_400_000] {
            let fixture = try RefreshFixture()
            let target = WidgetLocationTarget.saved(regionCode: "242")
            try fixture.seedObservation(target, age: 2_000)
            try fixture.seedForecast(target, age: 7_199)
            let store = WeatherWidgetRetryStore(containerURL: fixture.directory, retryInterval: 1_200, clock: fixture.time)
            store.failed(try ForecastClient().makeURL(regionCode: "242"), retryAfter: 2_400_000)
            store.failed(try CurrentWeatherClient().makeURL(latitude: 25, longitude: 121), retryAfter: 1_800_000)
            let planner = DPIPWidgetTimelinePlanner(
                staleAfter: 1_800, refreshInterval: 1_200, loadSnapshot: { fixture.observation($0) },
                loadForecast: { target, region, _ in
                    fixture.time.advance(milliseconds: 1_000, wallChange: change)
                    return fixture.forecast(target, region: region)
                },
                now: { XCTFail("Do not take an unrelated wall sample"); return .distantPast },
                coordinator: fixture.coordinator()
            )
            let plan = await planner.plan(for: target, family: .systemMedium)
            let now = fixture.time.now()
            XCTAssertEqual(plan.states.first?.date, now)
            XCTAssertEqual(plan.refresh?.clock.device, now)
            XCTAssertEqual(plan.refresh?.observation.nextEligible, now.addingTimeInterval(1_799))
            XCTAssertEqual(plan.refresh?.forecast.nextEligible, now.addingTimeInterval(2_399))
            XCTAssertEqual(plan.reloadDate, now.addingTimeInterval(1_799))
            XCTAssertEqual(plan.snapshot?.observationTime, RefreshFixture.seconds - 2_000)
            XCTAssertNil(plan.forecast)
            XCTAssertTrue(fixture.calls.requests.isEmpty)
        }
    }

    func testNewCalibrationDuringRefreshInvalidatesPreviouslyFreshForecast() async throws {
        let fixture = try RefreshFixture()
        let target = WidgetLocationTarget.saved(regionCode: "242")
        try fixture.seedObservation(target, age: 10)
        try fixture.seedForecast(target, age: 20)
        let planner = DPIPWidgetTimelinePlanner(
            staleAfter: 1_800, refreshInterval: 1_200, loadSnapshot: { fixture.observation($0) },
            loadForecast: { target, region, _ in
                fixture.time.advance(milliseconds: 10)
                let now = fixture.time.elapsedMilliseconds()
                let anchor = WidgetClockAnchor(serverUnixMilliseconds: Int64(RefreshFixture.seconds + 7_200) * 1_000,
                                               monotonicMilliseconds: now, requestStartedMilliseconds: now,
                                               bootSessionIdentifier: fixture.time.bootSessionIdentifier())
                do { try WidgetFileClockAnchorStore(containerURL: fixture.directory).publish(anchor, using: fixture.time) }
                catch { XCTFail("Cannot install replacement anchor: \(error)") }
                return fixture.forecast(target, region: region)
            }, now: { fixture.time.now() }, coordinator: fixture.coordinator()
        )
        let plan = await planner.plan(for: target, family: .systemLarge)
        XCTAssertEqual(plan.states.first?.isStale, true)
        XCTAssertNil(plan.forecast)
        XCTAssertTrue(fixture.calls.requests.isEmpty)
        XCTAssertEqual(plan.snapshot?.calibratedTimeOffsetMilliseconds, 7_199_990)
        XCTAssertEqual(plan.reloadDate, fixture.time.now().addingTimeInterval(300))
    }

    func testProductionPlannerProjectsTimeAndReusesBothCachesAcrossWallJump() async throws {
        let fixture = try RefreshFixture()
        let target = WidgetLocationTarget.saved(regionCode: "242")
        try fixture.seedObservation(target, age: 30)
        try fixture.seedForecast(target, age: 30)
        fixture.time.advance(milliseconds: 0, wallChange: 86_400_000)
        let planner = DPIPWidgetTimelinePlanner(
            staleAfter: 1_800, refreshInterval: 1_200,
            loadSnapshot: { fixture.observation($0) },
            loadForecast: { target, region, _ in fixture.forecast(target, region: region) },
            now: { fixture.time.now() }, coordinator: fixture.coordinator()
        )
        let plan = await planner.plan(for: target, family: .systemLarge)
        XCTAssertEqual(plan.refresh?.observation.outcome, .cacheReused)
        XCTAssertEqual(plan.refresh?.forecast.outcome, .cacheReused)
        XCTAssertEqual(plan.snapshot?.calibratedTimeOffsetMilliseconds, -86_400_000)
        XCTAssertEqual(fixture.observation(target)?.calibratedTimeOffsetMilliseconds, 0)
        XCTAssertEqual(plan.states.first?.isStale, false)
        XCTAssertNotNil(plan.forecast)
        XCTAssertEqual(plan.reloadDate, fixture.time.now().addingTimeInterval(1_170))
        XCTAssertEqual(plan.refresh?.observation.nextEligible, fixture.time.now().addingTimeInterval(1_170))
        XCTAssertEqual(plan.refresh?.forecast.nextEligible, fixture.time.now().addingTimeInterval(1_770))
        XCTAssertEqual(fixture.calls.requests, [])
    }

    func testMalformedForecastTriggersOnlyForecastAndRetryDateUsesHTTPDate() async throws {
        let fixture = try RefreshFixture()
        let target = WidgetLocationTarget.saved(regionCode: "242")
        try fixture.seedObservation(target, age: 30)
        try fixture.seedForecast(target, age: 30)
        let store = ForecastWidgetSnapshotStore(containerURL: fixture.directory)
        try Data("bad".utf8).write(to: XCTUnwrap(store.snapshotURL(for: target)))
        let url = try ForecastClient().makeURL(regionCode: "242")
        let response = try XCTUnwrap(HTTPURLResponse(url: url, statusCode: 429, httpVersion: nil, headerFields: [
            "Retry-After": "Wed, 21 Oct 2015 08:28:00 GMT", "Date": "Wed, 21 Oct 2015 07:28:00 GMT"
        ]))
        let error = try XCTUnwrap(WeatherWidgetRetryAfter(response))
        let report = await fixture.coordinator(forecastError: error).refresh(target: target, wantsForecast: true)
        XCTAssertEqual(report.observation.outcome, .cacheReused)
        XCTAssertEqual(report.forecast.outcome, .failed)
        XCTAssertEqual(report.forecast.nextEligible, fixture.time.now().addingTimeInterval(3_600))
        let retry = await fixture.coordinator().refresh(target: target, wantsForecast: true)
        XCTAssertEqual(retry.forecast.outcome, .backoff)
        XCTAssertEqual(fixture.calls.requests, ["forecast:242"])
    }

    func testNewLocationGenerationFencesBothProductsAfterRoundTrip() async throws {
        let fixture = try RefreshFixture()
        try fixture.seedObservation(.currentLocation, age: 2_000)
        let gate = RefreshTestGate()
        let coordinator = fixture.coordinator(transferGate: gate)
        let task = Task { await coordinator.refresh(target: .currentLocation, wantsForecast: true) }
        let joined = await eventually { await coordinator.transferCounts.waiters == 2 }
        XCTAssertTrue(joined)
        let storage = CurrentWeatherSnapshotStorage(containerURL: fixture.directory)
        let lease = WidgetPublicationAuthorization(budgetNanoseconds: 12_000_000_000)
        for region in ["433", "242"] {
            let token = try storage.beginWrite(for: .currentLocation, authorization: lease)
            try storage.recordCurrentLocation(region, using: token, authorization: lease)
        }
        await gate.open()
        let report = await task.value
        XCTAssertEqual(report.observation.outcome, .superseded)
        XCTAssertEqual(report.forecast.outcome, .superseded)
        XCTAssertNil(fixture.forecast(.currentLocation, region: "242"))
        XCTAssertEqual(fixture.observation(.currentLocation)?.observationTime, RefreshFixture.seconds - 2_000)
    }

    func testMissingCalibrationUsesOneAttemptAndPreservesBothProducts() async throws {
        let fixture = try RefreshFixture()
        try FileManager.default.removeItem(at: fixture.directory.appendingPathComponent("WidgetSnapshots/server-clock.json"))
        let report = await fixture.coordinator().refresh(target: .saved(regionCode: "242"), wantsForecast: true)
        XCTAssertEqual(report.clock.source, .device)
        XCTAssertEqual(report.observation.outcome, .updated)
        XCTAssertEqual(report.forecast.outcome, .updated)
        XCTAssertEqual(fixture.calls.requests.sorted(), ["clock", "forecast:242", "observation:25.0"])
    }

    func testFailedSharedTransferStillRevokesCurrentLocationReceipt() async throws {
        let fixture = try RefreshFixture()
        try fixture.seedObservation(.currentLocation, age: 2_000)
        let gate = RefreshTestGate()
        let coordinator = fixture.coordinator(transferGate: gate, observationError: URLError(.timedOut))
        let saved = Task { await coordinator.refresh(target: .saved(regionCode: "242"), wantsForecast: false) }
        let sent = await eventually { fixture.calls.requests == ["observation:25.0"] }
        XCTAssertTrue(sent)
        let current = Task { await coordinator.refresh(target: .currentLocation, wantsForecast: false) }
        let joined = await eventually { await coordinator.transferCounts.waiters == 2 }
        XCTAssertTrue(joined)
        XCTAssertNotNil(try fixture.forecastPublicationForCurrent())
        fixture.calls.append("revoked")
        await gate.open()
        let savedResult = await saved.value
        _ = await current.value
        XCTAssertEqual(savedResult.observation.outcome, .failed)
        XCTAssertNil(try fixture.forecastPublicationForCurrent())
        XCTAssertEqual(fixture.observation(.currentLocation)?.observationTime, RefreshFixture.seconds - 2_000)
        XCTAssertEqual(fixture.calls.requests.filter { $0.hasPrefix("observation:") }.count, 1)
    }

    func testQueuedRevocationFailureLeavesSharedSavedSubscriberEligible() async throws {
        let fixture = try RefreshFixture()
        try fixture.seedObservation(.currentLocation, age: 2_000)
        let gate = RefreshTestGate()
        let coordinator = fixture.coordinator(transferGate: gate, activeTransfers: 1)
        let blocker = Task { await coordinator.refresh(target: .saved(regionCode: "433"), wantsForecast: false) }
        let started = await eventually { fixture.calls.requests == ["observation:24.0"] }
        XCTAssertTrue(started)
        let current = Task { await coordinator.refresh(target: .currentLocation, wantsForecast: false) }
        let queued = await eventually { await coordinator.transferCounts.pending == 1 }
        XCTAssertTrue(queued)
        let saved = Task { await coordinator.refresh(target: .saved(regionCode: "242"), wantsForecast: false) }
        let joined = await eventually { await coordinator.transferCounts.waiters == 3 }
        XCTAssertTrue(joined)

        let state = fixture.publicationStatePath
        XCTAssertEqual(chflags(state, UInt32(UF_IMMUTABLE)), 0)
        defer { chflags(state, 0) }
        fixture.calls.append("revoked")
        await gate.open()
        let currentResult = await current.value
        let savedResult = await saved.value
        let blockerResult = await blocker.value
        XCTAssertEqual(currentResult.observation.outcome, .failed)
        XCTAssertEqual(savedResult.observation.outcome, .updated)
        XCTAssertEqual(blockerResult.observation.outcome, .updated)
        XCTAssertEqual(fixture.observation(.currentLocation)?.observationTime, RefreshFixture.seconds - 2_000)
        XCTAssertEqual(fixture.observation(.saved(regionCode: "242"))?.observationTime, RefreshFixture.seconds)
        XCTAssertEqual(fixture.calls.requests.filter { $0 == "observation:25.0" }.count, 1)
    }

    func testDeniedAfterSharedHTTPSuccessOrFailureSchedulesOnlyLocalRecovery() async throws {
        for error in [nil, WeatherWidgetRetryAfter.seconds(3_600)] {
            let fixture = try RefreshFixture()
            try fixture.seedObservation(.currentLocation, age: 2_000)
            let gate = RefreshTestGate()
            let coordinator = fixture.coordinator(transferGate: gate, observationError: error)
            let target = WidgetLocationTarget.saved(regionCode: "242")
            let saved = Task { await coordinator.refresh(target: target, wantsForecast: false) }
            let started = await eventually { fixture.calls.requests == ["observation:25.0"] }
            XCTAssertTrue(started)
            let current = Task { await coordinator.refresh(target: .currentLocation, wantsForecast: false) }
            let joined = await eventually { await coordinator.transferCounts.waiters == 2 }
            XCTAssertTrue(joined)

            let state = fixture.publicationStatePath
            XCTAssertEqual(chflags(state, UInt32(UF_IMMUTABLE)), 0)
            defer { chflags(state, 0) }
            fixture.calls.append("revoked")
            await gate.open()
            let result = await current.value
            let savedResult = await saved.value
            XCTAssertEqual(result.observation.outcome, .failed)
            XCTAssertEqual(result.observation.nextEligible, fixture.time.now().addingTimeInterval(300))
            XCTAssertEqual(savedResult.observation.outcome, error == nil ? .updated : .failed)
            XCTAssertEqual(fixture.observation(.currentLocation)?.observationTime, RefreshFixture.seconds - 2_000)
            XCTAssertNotNil(try fixture.forecastPublicationForCurrent())
            XCTAssertEqual(chflags(state, 0), 0)
            fixture.time.advance(milliseconds: 300_000)

            let recovered = await fixture.coordinator().refresh(target: .currentLocation, wantsForecast: false)
            XCTAssertEqual(recovered.observation.outcome, .invalidated)
            XCTAssertNil(try fixture.forecastPublicationForCurrent())
            if error != nil {
                let held = await fixture.coordinator().refresh(target: target, wantsForecast: false)
                XCTAssertEqual(held.observation.outcome, .backoff)
                XCTAssertEqual(held.observation.nextEligible, fixture.time.now().addingTimeInterval(3_300))
            }
            XCTAssertEqual(fixture.calls.requests.filter { $0 == "observation:25.0" }.count, 1)
        }
    }

    func testForecastFallbackCannotMaskFailedRevocation() async throws {
        let fixture = try RefreshFixture()
        try fixture.seedObservation(.currentLocation, age: 100)
        try fixture.seedForecast(.currentLocation, age: 2_000)
        let gate = RefreshTestGate()
        let coordinator = fixture.coordinator(transferGate: gate, responseAge: 2_000)
        let planner = DPIPWidgetTimelinePlanner(
            staleAfter: CurrentWeatherWidgetTimeline.defaultStaleAfter, refreshInterval: 1_200,
            loadSnapshot: { fixture.observation($0) }, loadForecast: { target, region, _ in
                fixture.forecast(target, region: region)
            }, now: { fixture.time.now() }, coordinator: coordinator
        )
        let task = Task { await planner.plan(for: .currentLocation, family: .systemMedium) }
        let started = await eventually { fixture.calls.requests.contains("forecast:242") }
        XCTAssertTrue(started)

        let state = fixture.publicationStatePath
        XCTAssertEqual(chflags(state, UInt32(UF_IMMUTABLE)), 0)
        defer { chflags(state, 0) }
        fixture.calls.append("revoked")
        await gate.open()
        let plan = await task.value
        XCTAssertEqual(plan.refresh?.observation.outcome, .failed)
        XCTAssertEqual(plan.refresh?.forecast.outcome, .failed)
        XCTAssertEqual(plan.reloadDate, fixture.time.now().addingTimeInterval(300))
        XCTAssertEqual(plan.snapshot?.observationTime, RefreshFixture.seconds - 100)
        XCTAssertEqual(plan.forecast?.updateTime, Int64(RefreshFixture.seconds - 2_000) * 1_000)
        XCTAssertEqual(fixture.calls.requests, ["location", "forecast:242", "revoked"])
    }

    func testColdForecastAwaitingRebindKeepsObservationRevocationFailure() async throws {
        let fixture = try RefreshFixture()
        let gate = RefreshTestGate()
        let coordinator = fixture.coordinator(observationGate: gate)
        let task = Task { await coordinator.refresh(target: .currentLocation, wantsForecast: true) }
        let waitingForObservation = await eventually {
            let calls = fixture.calls.requests
            let waiting = await coordinator.transferCounts.waiters
            return calls.contains("forecast:242") && calls.contains("observation:25.0") && waiting == 1
        }
        XCTAssertTrue(waitingForObservation)

        let state = fixture.publicationStatePath
        XCTAssertEqual(chflags(state, UInt32(UF_IMMUTABLE)), 0)
        defer { chflags(state, 0) }
        fixture.calls.append("revoked")
        await gate.open()
        let result = await task.value
        XCTAssertEqual(result.locationRevocation, .failed)
        XCTAssertEqual(result.observation.outcome, .failed)
        XCTAssertEqual(result.forecast.outcome, .failed)
        XCTAssertNil(fixture.observation(.currentLocation))
        XCTAssertNil(fixture.forecast(.currentLocation, region: "242"))
    }

    func testDeniedRevocationWithSupersededOrExpiredLeasePreservesNewerIdentity() async throws {
        for expired in [false, true] {
            let fixture = try RefreshFixture()
            let storage = CurrentWeatherSnapshotStorage(containerURL: fixture.directory)
            let fence = WeatherPublicationFence(containerURL: fixture.directory)
            let lease = WidgetPublicationAuthorization(budgetNanoseconds: 12_000_000_000)
            let token = try storage.beginWrite(for: .currentLocation, authorization: lease)
            try storage.recordCurrentLocation("242", using: token, authorization: lease)
            let denied = fixture.coordinator(locationAllowed: false, checkPermission: {
                if expired {
                    fixture.time.advance(milliseconds: 12_000)
                } else {
                    do {
                        let newer = try storage.beginWrite(for: .currentLocation, authorization: lease)
                        try storage.recordCurrentLocation("433", using: newer, authorization: lease)
                    } catch {
                        XCTFail("Could not establish the newer location: \(error)")
                    }
                }
            })
            let report = await denied.refresh(target: .currentLocation, wantsForecast: true)
            XCTAssertEqual(report.observation.outcome, expired ? .cancelled : .superseded)
            XCTAssertEqual(report.forecast.outcome, expired ? .cancelled : .superseded)
            XCTAssertEqual(report.locationRevocation, expired ? .cancelled : .superseded)
            XCTAssertEqual(try fence.refreshIdentity(for: .currentLocation).locationRegion, expired ? "242" : "433")
            XCTAssertEqual(fixture.calls.requests, [])
        }
    }

    func testPermissionLossDuringTransferPreventsBothPublications() async throws {
        let fixture = try RefreshFixture()
        try fixture.seedObservation(.currentLocation, age: 2_000)
        let gate = RefreshTestGate()
        let coordinator = fixture.coordinator(transferGate: gate)
        let task = Task { await coordinator.refresh(target: .currentLocation, wantsForecast: true) }
        let joined = await eventually { await coordinator.transferCounts.waiters == 2 }
        XCTAssertTrue(joined)
        fixture.calls.append("revoked")
        await gate.open()
        let report = await task.value
        XCTAssertNotEqual(report.observation.outcome, .updated)
        XCTAssertNotEqual(report.forecast.outcome, .updated)
        XCTAssertNil(try fixture.forecastPublicationForCurrent())
        XCTAssertNil(fixture.forecast(.currentLocation, region: "242"))
    }

    func testTrustedCalibrationRepairsFutureHighWaterMarks() async throws {
        let fixture = try RefreshFixture()
        let target = WidgetLocationTarget.saved(regionCode: "242")
        try fixture.seedObservation(target, age: -121)
        try fixture.seedForecast(target, age: -121)
        let result = await fixture.coordinator().refresh(target: target, wantsForecast: true)
        XCTAssertEqual(result.observation.outcome, .updated)
        XCTAssertEqual(result.forecast.outcome, .updated)
        XCTAssertEqual(fixture.observation(target)?.observationTime, RefreshFixture.seconds)
        XCTAssertEqual(fixture.forecast(target, region: "242")?.updateTime, Int64(RefreshFixture.seconds) * 1_000)
    }

    func testSnapshotUsesOneOfflineSampleAndRejectsFutureObservations() throws {
        let fixture = try RefreshFixture()
        let target = WidgetLocationTarget.saved(regionCode: "242")
        let planner = DPIPWidgetTimelinePlanner(staleAfter: 1_800, refreshInterval: 1_200,
            loadSnapshot: { fixture.observation($0) }, loadForecast: { _, _, _ in nil },
            now: { .distantPast }, coordinator: nil)
        let dependencies = DPIPWidgetProviderDependencies(loadSnapshot: { fixture.observation($0) },
            timelinePlanner: planner, loadForecast: { target, region, _ in fixture.forecast(target, region: region) })
        let now = Int64(RefreshFixture.seconds) * 1_000
        let sample = WidgetClockSample(effectiveUnixMilliseconds: now, deviceUnixMilliseconds: now - 3_600_000,
                                       source: .persisted)
        func read() -> DPIPWidgetSnapshotContent {
            dependencies.snapshotContent(for: target, at: sample.device, family: .systemMedium,
                                         isPreview: false, sample: sample)
        }
        try fixture.seedObservation(target, age: 120)
        for age in [7_199, 7_200, 9_000] {
            try fixture.seedForecast(target, age: age, replace: age != 7_199)
            XCTAssertEqual(read().forecast != nil, age < 7_200)
        }
        try fixture.seedObservation(target, age: -121)
        XCTAssertNil(read().snapshot)
        XCTAssertTrue(fixture.calls.requests.isEmpty)
    }

    func testMissingCatalogAndConfirmedRemovalHaveDistinctOutcomes() async throws {
        let fixture = try RefreshFixture()
        let target = WidgetLocationTarget.saved(regionCode: "242")
        try fixture.seedObservation(target, age: 30)
        let fence = WeatherPublicationFence(containerURL: fixture.directory)
        try fence.replaceCatalog(nil)
        let missing = await fixture.coordinator().refresh(target: target, wantsForecast: true)
        XCTAssertEqual(missing.observation.outcome, .unavailable)
        XCTAssertNotNil(fixture.observation(target))
        try fence.replaceCatalog(Data(#"{"schemaVersion":1,"locations":[]}"#.utf8))
        let removed = await fixture.coordinator().refresh(target: target, wantsForecast: true)
        XCTAssertEqual(removed.observation.outcome, .invalidated)
        XCTAssertNil(fixture.observation(target))
        XCTAssertEqual(fixture.calls.requests, [])
    }

    func testRepeatedTimelineCallsHonorPersistentBackoffForOnlyFailedProduct() async throws {
        let fixture = try RefreshFixture()
        let target = WidgetLocationTarget.saved(regionCode: "242")
        try fixture.seedObservation(target, age: 60)
        for expected in [WeatherWidgetProductOutcome.failed, .backoff, .backoff] {
            let planner = DPIPWidgetTimelinePlanner(
                staleAfter: 1_800, refreshInterval: 1_200, loadSnapshot: { fixture.observation($0) },
                loadForecast: { target, region, _ in fixture.forecast(target, region: region) },
                now: { fixture.time.now() },
                coordinator: fixture.coordinator(forecastError: URLError(.notConnectedToInternet))
            )
            let plan = await planner.plan(for: target, family: .systemMedium)
            XCTAssertEqual(plan.refresh?.forecast.outcome, expected)
            XCTAssertEqual(plan.refresh?.observation.outcome, .cacheReused)
            XCTAssertNotNil(plan.snapshot)
        }
        XCTAssertEqual(fixture.calls.requests, ["forecast:242"])
    }

    func testFailedRetryPersistenceRetainsProcessLocalServerDelay() throws {
        let fixture = try RefreshFixture()
        let invalid = fixture.directory.appendingPathComponent("not-a-directory")
        try Data().write(to: invalid)
        let retry = WeatherWidgetRetryStore(containerURL: invalid, retryInterval: 1_200, clock: fixture.time)
        let url = try ForecastClient().makeURL(regionCode: "242")
        let other = try ForecastClient().makeURL(regionCode: "433")
        XCTAssertEqual(retry.failed(url, retryAfter: 3_600_000), 3_600_000)
        fixture.time.advance(milliseconds: 1_200_000)
        XCTAssertEqual(retry.remaining(for: url), 2_400_000)
        XCTAssertEqual(retry.remaining(for: other), 0)
    }

    func testParallelCurrentLocationConsumersShareFixAndBothProducts() async throws {
        let fixture = try RefreshFixture()
        let gate = RefreshTestGate()
        let coordinator = fixture.coordinator(transferGate: gate)
        let first = Task { await coordinator.refresh(target: .currentLocation, wantsForecast: true) }
        let started = await eventually { await coordinator.transferCounts.waiters == 2 }
        XCTAssertTrue(started)
        let second = Task { await coordinator.refresh(target: .currentLocation, wantsForecast: true) }
        let joined = await eventually { await coordinator.transferCounts.waiters == 4 }
        XCTAssertTrue(joined)
        await gate.open()
        let reports = await [first.value, second.value]
        XCTAssertEqual(reports.map { $0.observation.outcome }.filter { $0 == .updated }.count, 1)
        XCTAssertEqual(reports.map { $0.forecast.outcome }.filter { $0 == .updated }.count, 1)
        XCTAssertEqual(fixture.calls.requests.sorted(), ["forecast:242", "location", "observation:25.0"])
        XCTAssertNotNil(fixture.forecast(.currentLocation, region: "242"))
    }

    private func eventually(_ condition: @escaping @Sendable () async -> Bool) async -> Bool {
        let started = DispatchTime.now().uptimeNanoseconds
        while DispatchTime.now().uptimeNanoseconds - started < 3_000_000_000 {
            if await condition() { return true }
            await Task.yield()
        }
        return false
    }
}

private struct SlowCalibration: WidgetServerTimeSource {
    let gate: RefreshTestGate
    func serverTimeUnixMilliseconds() async throws -> Int64 {
        await gate.wait()
        throw URLError(.timedOut)
    }
}

private actor RefreshTestGate {
    private var openState = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    func wait() async {
        guard !openState else { return }
        await withCheckedContinuation { waiters.append($0) }
    }

    func open() {
        openState = true
        for waiter in waiters { waiter.resume() }
        waiters.removeAll()
    }
}

private final class RefreshCalls: @unchecked Sendable {
    private let lock = NSLock()
    private var events: [String] = []

    var requests: [String] { lock.withLock { events } }
    func append(_ event: String) { lock.withLock { events.append(event) } }
}

private final class RefreshFixtureTime: WidgetMonotonicTimeSource, WidgetWallTimeSource, @unchecked Sendable {
    private let lock = NSLock()
    private let boot: UUID?
    private var elapsed: Int64 = 200_000
    private var wall: Int64 = Int64(RefreshFixture.seconds) * 1_000

    init(boot: UUID? = UUID()) { self.boot = boot }
    func bootSessionIdentifier() -> UUID? { boot }
    func elapsedMilliseconds() -> Int64 { lock.withLock { elapsed } }
    func now() -> Date { lock.withLock { Date(timeIntervalSince1970: Double(wall) / 1_000) } }
    func advance(milliseconds: Int64, wallChange: Int64 = 0) {
        lock.withLock {
            elapsed += milliseconds
            wall += milliseconds + wallChange
        }
    }
}

private struct RefreshUnexpectedClockRequest: WidgetServerTimeSource {
    let calls: RefreshCalls

    func serverTimeUnixMilliseconds() async throws -> Int64 {
        calls.append("clock")
        throw WidgetServerClockError.timedOut
    }
}

private final class RefreshFixture: Sendable {
    static let seconds = 1_800_000_000
    let directory: URL
    let time = RefreshFixtureTime()
    let calls = RefreshCalls()
    let locations: [String: WidgetResolvedWeatherLocation] = [
        "242": CurrentWeatherWidgetTestFixtures.resolvedLocation(address: .saved(regionCode: "242"),
            regionCode: "242", regionName: "新莊區", latitude: 25, longitude: 121),
        "433": CurrentWeatherWidgetTestFixtures.resolvedLocation(address: .saved(regionCode: "433"),
            regionCode: "433", regionName: "沙鹿區", latitude: 24, longitude: 120),
    ]

    init() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let fence = WeatherPublicationFence(containerURL: directory)
        try FileManager.default.createDirectory(at: fence.directory, withIntermediateDirectories: true)
        let catalog: [String: Any] = [
            "schemaVersion": 1,
            "locations": locations.values.map { [
                "regionCode": $0.regionCode, "displayName": $0.regionName, "administrativeAreaName": "臺灣",
                "latitude": $0.latitude, "longitude": $0.longitude
            ] as [String: Any] }
        ]
        try fence.replaceCatalog(JSONSerialization.data(withJSONObject: catalog))
        let store = WidgetFileClockAnchorStore(containerURL: directory)
        try store.publish(WidgetClockAnchor(
            serverUnixMilliseconds: Int64(Self.seconds) * 1_000, monotonicMilliseconds: time.elapsedMilliseconds(),
            requestStartedMilliseconds: time.elapsedMilliseconds(), bootSessionIdentifier: time.bootSessionIdentifier()
        ), using: time)
    }

    deinit { try? FileManager.default.removeItem(at: directory) }

    func location(_ target: WidgetLocationTarget) -> WidgetResolvedWeatherLocation? {
        switch target {
        case .saved(let region): return locations[region]
        case .currentLocation:
            return CurrentWeatherWidgetTestFixtures.resolvedLocation(regionCode: "242", regionName: "新莊區",
                                                                     latitude: 25, longitude: 121)
        case .invalid: return nil
        }
    }

    func observation(_ target: WidgetLocationTarget) -> CurrentWeatherWidgetSnapshot? {
        WidgetSnapshotStore(containerURL: directory).loadCurrentWeatherSnapshot(for: target)
    }

    func forecast(_ target: WidgetLocationTarget, region: String) -> ForecastWidgetSnapshot? {
        ForecastWidgetSnapshotStore(containerURL: directory).loadCandidate(for: target, regionCode: region)
    }

    var publicationStatePath: String {
        WeatherPublicationFence(containerURL: directory).directory.appendingPathComponent("weather-publication.json").path
    }

    func forecastPublicationForCurrent() throws -> ForecastWidgetRefreshService.Publication? {
        try ForecastWidgetSnapshotStore(containerURL: directory).beginPublication(for: .currentLocation)
    }

    func seedObservation(_ target: WidgetLocationTarget, age: Int, replace: Bool = false) throws {
        let location = try XCTUnwrap(location(target))
        let forecastBeforeReplacement = replace ? forecast(target, region: location.regionCode) : nil
        if replace {
            try CurrentWeatherSnapshotStorage(containerURL: directory).remove(for: location.address)
        }
        let dto = try CurrentWeatherWidgetTestFixtures.observation(time: Self.seconds - age)
        let snapshot = CurrentWeatherWidgetSnapshotFactory.make(
            observation: dto, location: location,
            time: .init(calibratedNowUnixMilliseconds: Int64(Self.seconds) * 1_000, calibratedTimeOffsetMilliseconds: 0)
        )
        _ = try CurrentWeatherWidgetTestFixtures.seed(snapshot, at: location.address, containerURL: directory)
        if let forecastBeforeReplacement {
            _ = try ForecastWidgetSnapshotStore(containerURL: directory).write(forecastBeforeReplacement, for: target)
        }
    }

    func seedForecast(_ target: WidgetLocationTarget, age: Int, replace: Bool = false) throws {
        let location = try XCTUnwrap(location(target))
        let store = ForecastWidgetSnapshotStore(containerURL: directory)
        if replace, let file = store.snapshotURL(for: target) { try FileManager.default.removeItem(at: file) }
        let dto = try Self.forecastDTO(age: age)
        let result = try XCTUnwrap(ForecastWidgetSnapshot(
            sourceIdentifier: location.address.sourceIdentifier,
            regionCode: location.regionCode, updateTime: dto.updateTime,
            receivedAt: Int64(Self.seconds) * 1_000, points: dto.points
        ))
        XCTAssertTrue(try store.write(result, for: target))
    }

    private static func forecastDTO(age: Int = 0) throws -> ForecastRemoteDTO {
        let bytes = Data("""
        {"updateTime": \(Int64(seconds - age) * 1_000), "forecast": [
          {"time":"09:00", "temperature":23, "pop":5, "weather":"晴", "weatherCode":100}
        ]}
        """.utf8)
        return try JSONDecoder().decode(ForecastRemoteDTO.self, from: bytes)
    }

    func current(_ region: String) -> WidgetResolvedWeatherLocation? {
        guard let town = locations[region] else { return nil }
        return CurrentWeatherWidgetTestFixtures.resolvedLocation(regionCode: region, regionName: town.regionName,
                                                                 latitude: town.latitude, longitude: town.longitude)
    }

    func coordinator(
        transferGate: RefreshTestGate? = nil, observationGate: RefreshTestGate? = nil,
        deadline: RefreshTestGate? = nil, observationError: (any Error)? = nil, forecastError: (any Error)? = nil,
        activeTransfers: Int = 4, region: String = "242", clockSource: (any WidgetServerTimeSource)? = nil,
        budget: UInt64 = WidgetPublicationAuthorization.weatherRefreshBudget,
        responseAge: Int = 0, locationAllowed: Bool = true, locationResult: WidgetCurrentLocationResult? = nil,
        checkPermission: @escaping @MainActor @Sendable () -> Void = {},
        onAcquireLocation: @escaping @MainActor @Sendable () -> Void = {}
    ) -> WeatherWidgetRefreshCoordinator {
        WeatherWidgetRefreshCoordinator(
            containerURL: directory, interval: 1_200,
            clock: .init(deviceClock: time, monotonicClock: time,
                         serverTimeSource: clockSource ?? RefreshUnexpectedClockRequest(calls: calls),
                         anchorStore: .init(containerURL: directory)),
            dependencies: .init(
                loadObservation: { self.observation($0) },
                resolveSaved: { target in
                    guard let catalog = WidgetLocationCatalogStore(containerURL: self.directory).load()
                    else { return .unavailable }
                    guard let location = SavedWidgetLocationResolver(catalog: catalog).resolve(target: target)
                    else { return .removed }
                    return .configured(location)
                },
                locationAuthorized: {
                    checkPermission()
                    return locationAllowed && !self.calls.requests.contains("revoked")
                },
                acquireLocation: {
                    self.calls.append("location")
                    onAcquireLocation()
                    return locationResult ?? .acquired(.init(latitude: 25, longitude: 121)!)
                },
                resolveTownship: { _ in self.current(region) },
                townForRegion: { self.current($0) },
                fetchObservation: { latitude, _ in
                    self.calls.append("observation:\(latitude)")
                    await transferGate?.wait()
                    await observationGate?.wait()
                    if let observationError { throw observationError }
                    return try CurrentWeatherWidgetTestFixtures.observation(time: Self.seconds - responseAge)
                },
                fetchForecast: { region in
                    self.calls.append("forecast:\(region)")
                    await transferGate?.wait()
                    if let forecastError { throw forecastError }
                    return try Self.forecastDTO(age: responseAge)
                }
            ),
            activeTransfers: activeTransfers, budget: budget,
            retry: .init(containerURL: directory, retryInterval: 1_200, clock: time),
            monotonic: { UInt64(self.time.elapsedMilliseconds()) * 1_000_000 },
            wait: { interval in
                if let deadline { await deadline.wait() }
                else { try await Task.sleep(nanoseconds: interval) }
            }
        )
    }
}

private final class StalledWeatherResponse: URLProtocol {
    static let events = RefreshCalls()

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let response = HTTPURLResponse(url: request.url!, statusCode: 429, httpVersion: nil,
                                       headerFields: ["Retry-After": "3600"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        // URLSession may buffer headers until it sees the first bytes.
        // Deliver a partial body so the delegate can observe the response.
        client?.urlProtocol(self, didLoad: Data(repeating: 32, count: 2_048))
        Self.events.append("headers")
    }

    override func stopLoading() { Self.events.append("stop") }
}
