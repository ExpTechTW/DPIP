import XCTest
@testable import Runner

final class CurrentWeatherSnapshotStorageTests: XCTestCase {
    private var containerURL: URL!

    override func setUpWithError() throws {
        containerURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(
                UUID().uuidString,
                isDirectory: true
            )
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: containerURL)
        containerURL = nil
    }

    func testClearAndRecreationNeverRestoreAuthorization() throws {
        for address in [CurrentWeatherSnapshotAddress.currentLocation, .saved(regionCode: "407")] {
            let old = try storage.beginWrite(for: address)
            try storage.removeAll()
            let reopened = CurrentWeatherSnapshotStorage(containerURL: containerURL)
            let replacement = try reopened.beginWrite(for: address)
            let bytes = snapshotData(sourceIdentifier: address.sourceIdentifier,
                                     regionCode: "407", observationTime: 200)
            XCTAssertThrowsError(try reopened.replace(bytes, using: old))
            XCTAssertEqual(try reopened.replace(bytes, using: replacement), .written)
        }
    }

    func testTargetTombstoneSuppressesLegacyFallbackAndPreservesIndependentCache() throws {
        let address = CurrentWeatherSnapshotAddress.saved(regionCode: "407")
        let independent = CurrentWeatherSnapshotAddress.currentLocation
        let old = try storage.beginWrite(for: address)
        let other = try storage.beginWrite(for: independent)
        let legacy = containerURL.appendingPathComponent("WidgetSnapshots/current-weather.json")
        let bytes = snapshotData(sourceIdentifier: address.sourceIdentifier,
                                 regionCode: "407", observationTime: 200)
        try bytes.write(to: legacy, options: .atomic)
        XCTAssertEqual(try storage.loadObservation(for: address), bytes)
        try storage.remove(for: address)
        let reopened = CurrentWeatherSnapshotStorage(containerURL: containerURL)
        let newest = try reopened.beginWrite(for: address)
        XCTAssertNil(try reopened.loadObservation(for: address))
        XCTAssertTrue(FileManager.default.fileExists(atPath: legacy.path))
        XCTAssertThrowsError(try reopened.replace(bytes, using: old))
        XCTAssertEqual(try reopened.replace(snapshotData(
            sourceIdentifier: independent.sourceIdentifier, regionCode: "110",
            observationTime: 100
        ), using: other), .written)
        XCTAssertEqual(try reopened.replace(bytes, using: newest), .written)
    }

    func testCurrentLocationABARejectsOldObservationEvenWithNewerTimestamp() throws {
        let address = CurrentWeatherSnapshotAddress.currentLocation
        func payload(_ region: String, _ timestamp: Int) -> Data {
            snapshotData(sourceIdentifier: address.sourceIdentifier,
                         regionCode: region, observationTime: timestamp)
        }
        let firstA = try storage.beginWrite(for: address)
        XCTAssertEqual(try storage.replace(payload("407", 100), using: firstA), .written)
        let delayedA = try storage.beginWrite(for: address)
        let b = try storage.beginWrite(for: address)
        XCTAssertEqual(try storage.replace(payload("110", 200), using: b), .written)
        let nextA = try storage.beginWrite(for: address)
        XCTAssertEqual(try storage.replace(payload("407", 100), using: nextA), .written)
        XCTAssertEqual(try storage.replace(payload("407", 999), using: delayedA), .rejected)
        XCTAssertEqual(try cachedSnapshot(for: address).observationTime, 100)
    }

    func testSavedCatalogRemovalFencesDelayedApplicationAndExtensionWrites() throws {
        let address = CurrentWeatherSnapshotAddress.saved(regionCode: "407")
        let catalog = Data(#"{"schemaVersion":1,"locations":[{"regionCode":"407","displayName":"West","administrativeAreaName":"Taichung","latitude":24.18,"longitude":120.64}]}"#.utf8)
        let empty = Data(#"{"schemaVersion":1,"locations":[]}"#.utf8)
        try WidgetSnapshotFile.replace(catalog, kind: .locationCatalog, in: containerURL)
        let token = try storage.beginWrite(for: address)
        let bytes = snapshotData(sourceIdentifier: address.sourceIdentifier,
                                 regionCode: "407", observationTime: 200)
        XCTAssertEqual(try storage.replace(bytes, using: token), .written)
        try WidgetSnapshotFile.replace(empty, kind: .locationCatalog, in: containerURL)
        XCTAssertNil(try storage.loadObservation(for: address))
        try WidgetSnapshotFile.replace(catalog, kind: .locationCatalog, in: containerURL)
        XCTAssertThrowsError(try storage.replace(bytes, using: token))
    }

    func testExpiredAuthorizationPreservesValidObservationAndNewerRefreshSupersedesOld() throws {
        let address = CurrentWeatherSnapshotAddress.currentLocation
        let original = snapshotData(sourceIdentifier: address.sourceIdentifier,
                                    regionCode: "407", observationTime: 100)
        let updated = snapshotData(sourceIdentifier: address.sourceIdentifier,
                                   regionCode: "407", observationTime: 200)
        let monotonic = TestMonotonicClock(milliseconds: 0)
        let expired = WidgetPublicationAuthorization(
            budgetNanoseconds: 5, now: { UInt64(monotonic.elapsedMilliseconds()) }
        )
        let first = try storage.beginWrite(for: address, authorization: expired)
        XCTAssertEqual(try storage.replace(original, using: first, authorization: expired), .written)
        monotonic.set(milliseconds: 5)
        XCTAssertThrowsError(try storage.replace(updated, using: first, authorization: expired))
        XCTAssertEqual(try storage.loadObservation(for: address), original)

        let eligible = WidgetPublicationAuthorization(budgetNanoseconds: 10_000_000_000)
        let older = try storage.beginWrite(for: address, authorization: eligible)
        let latest = try storage.beginWrite(for: address, authorization: eligible)
        XCTAssertThrowsError(try storage.replace(updated, using: older, authorization: eligible))
        XCTAssertEqual(try storage.replace(updated, using: latest, authorization: eligible), .written)
    }

    func testDeadlineReturnsBeforeNonCooperativeTransportAndRejectsLateWrite() async throws {
        let address = CurrentWeatherSnapshotAddress.currentLocation
        let store = storage
        let gate = AsyncOperationGate()
        let started = expectation(description: "transport entered its non-cooperative wait")
        let attempted = expectation(description: "transport attempted publication after release")
        let timer = AsyncOperationGate()
        let monotonic = TestMonotonicClock(milliseconds: 0)
        let bytes = snapshotData(sourceIdentifier: address.sourceIdentifier,
                                 regionCode: "407", observationTime: 200)
        let caller = Task {
            await WidgetPublicationAuthorization.run(
                budgetNanoseconds: 200_000_000, unavailable: false,
                now: { UInt64(monotonic.elapsedMilliseconds()) * 1_000_000 },
                wait: { _ in await timer.wait() }
            ) { authorization in
                let token = try! store.beginWrite(for: address, authorization: authorization)
                started.fulfill()
                await gate.wait()
                let result = try? store.replace(bytes, using: token, authorization: authorization)
                XCTAssertNil(result)
                attempted.fulfill()
                return result == .written
            }
        }
        await fulfillment(of: [started], timeout: 5)
        // Fire the independently controlled timeout, then await the caller
        // while the transport is still deliberately blocked.
        monotonic.set(milliseconds: 200)
        await timer.open()
        let refreshed = await caller.value
        XCTAssertFalse(refreshed)
        XCTAssertNil(try store.loadObservation(for: address))
        await gate.open()
        await fulfillment(of: [attempted], timeout: 5)
        XCTAssertNil(try store.loadObservation(for: address))
    }

    func testCancelledCallerRevokesAuthorizationBeforeTransportResumes() async throws {
        let address = CurrentWeatherSnapshotAddress.currentLocation
        let store = storage
        let gate = AsyncOperationGate()
        let started = expectation(description: "transport started")
        let attempted = expectation(description: "transport attempted publication")
        let original = snapshotData(sourceIdentifier: address.sourceIdentifier,
                                    regionCode: "407", observationTime: 100)
        let bytes = snapshotData(sourceIdentifier: address.sourceIdentifier,
                                 regionCode: "407", observationTime: 200)
        XCTAssertEqual(try store.replace(original, using: store.beginWrite(for: address)), .written)
        let caller = Task {
            await WidgetPublicationAuthorization.run(
                budgetNanoseconds: 10_000_000_000, unavailable: false
            ) { authorization in
                let token = try! store.beginWrite(for: address, authorization: authorization)
                started.fulfill()
                await gate.wait()
                let result = try? store.replace(bytes, using: token, authorization: authorization)
                XCTAssertNil(result)
                attempted.fulfill()
                return result == .written
            }
        }
        await fulfillment(of: [started], timeout: 5)
        caller.cancel()
        let refreshed = await caller.value
        XCTAssertFalse(refreshed)
        await gate.open()
        await fulfillment(of: [attempted], timeout: 5)
        XCTAssertEqual(try store.loadObservation(for: address), original)
    }

    func testCurrentLocationResolvesCanonicalURL() {
        let url = storage.snapshotURL(for: .currentLocation)

        XCTAssertEqual(
            url,
            containerURL
                .appendingPathComponent(
                    "WidgetSnapshots",
                    isDirectory: true
                )
                .appendingPathComponent(
                    "current-weather",
                    isDirectory: true
                )
                .appendingPathComponent("current-location.json")
        )
    }

    func testSavedRegionResolvesCanonicalURL() {
        let url = storage.snapshotURL(
            for: .saved(regionCode: "407")
        )

        XCTAssertEqual(
            url,
            containerURL
                .appendingPathComponent(
                    "WidgetSnapshots",
                    isDirectory: true
                )
                .appendingPathComponent(
                    "current-weather",
                    isDirectory: true
                )
                .appendingPathComponent("region-407.json")
        )
    }

    func testReplaceCreatesMissingIntermediateDirectories()
        throws
    {
        let address = CurrentWeatherSnapshotAddress.currentLocation
        let token = try storage.beginWrite(for: address)

        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "current-location",
                    regionCode: "407",
                    observationTime: 100
                ),
                using: token
            ),
            .written
        )

        var isDirectory: ObjCBool = false
        let directoryExists = FileManager.default.fileExists(
            atPath: storage.snapshotURL(for: address)
                .deletingLastPathComponent().path,
            isDirectory: &isDirectory
        )

        XCTAssertTrue(directoryExists)
        XCTAssertTrue(isDirectory.boolValue)
    }

    func testSchemaSevenApparentTemperatureSurvivesStorageRoundTrip() throws {
        let address = CurrentWeatherSnapshotAddress.saved(regionCode: "407")
        let token = try storage.beginWrite(for: address)
        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "region:407",
                    regionCode: "407",
                    observationTime: 100,
                    apparentTemperature: 27.089955502470914
                ),
                using: token
            ),
            .written
        )
        let cached = try cachedSnapshot(for: address)
        XCTAssertEqual(cached.schemaVersion, 7)
        XCTAssertEqual(
            try XCTUnwrap(cached.apparentTemperature),
            27.089955502470914,
            accuracy: 1e-9
        )
    }

    func testNewerObservationTimeWins() throws {
        let address = CurrentWeatherSnapshotAddress.saved(
            regionCode: "407"
        )
        let first = try storage.beginWrite(for: address)
        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "region:407",
                    regionCode: "407",
                    observationTime: 100
                ),
                using: first
            ),
            .written
        )
        let second = try storage.beginWrite(for: address)

        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "region:407",
                    regionCode: "407",
                    observationTime: 200
                ),
                using: second
            ),
            .written
        )
        XCTAssertEqual(try cachedSnapshot(for: address).observationTime, 200)
    }

    func testOlderObservationArrivingLaterIsRejected() throws {
        let address = CurrentWeatherSnapshotAddress.saved(
            regionCode: "407"
        )
        let olderRefresh = try storage.beginWrite(for: address)
        let newerRefresh = try storage.beginWrite(for: address)

        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "region:407",
                    regionCode: "407",
                    observationTime: 200
                ),
                using: newerRefresh
            ),
            .written
        )
        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "region:407",
                    regionCode: "407",
                    observationTime: 100
                ),
                using: olderRefresh
            ),
            .rejected
        )
        XCTAssertEqual(try cachedSnapshot(for: address).observationTime, 200)
    }

    func testSavedRegionOlderGenerationWithNewerObservationWins()
        throws
    {
        let address = CurrentWeatherSnapshotAddress.saved(
            regionCode: "407"
        )
        let olderRefresh = try storage.beginWrite(for: address)
        let newerRefresh = try storage.beginWrite(for: address)

        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "region:407",
                    regionCode: "407",
                    observationTime: 100
                ),
                using: newerRefresh
            ),
            .written
        )
        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "region:407",
                    regionCode: "407",
                    observationTime: 200
                ),
                using: olderRefresh
            ),
            .written
        )
        XCTAssertEqual(try cachedSnapshot(for: address).observationTime, 200)
    }

    func testSameObservationNewerCurrentLocationTownshipWins()
        throws
    {
        let address = CurrentWeatherSnapshotAddress.currentLocation
        let region407 = try storage.beginWrite(for: address)
        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "current-location",
                    regionCode: "407",
                    observationTime: 100
                ),
                using: region407
            ),
            .written
        )
        let region110 = try storage.beginWrite(for: address)

        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "current-location",
                    regionCode: "110",
                    observationTime: 100
                ),
                using: region110
            ),
            .written
        )
        XCTAssertEqual(try cachedSnapshot(for: address).regionCode, "110")
    }

    func testSameObservationOlderCurrentLocationCannotRevertTownship()
        throws
    {
        let address = CurrentWeatherSnapshotAddress.currentLocation
        let older407 = try storage.beginWrite(for: address)
        let newer110 = try storage.beginWrite(for: address)

        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "current-location",
                    regionCode: "110",
                    observationTime: 100
                ),
                using: newer110
            ),
            .written
        )
        let bytesAfterNewerWrite = try Data(
            contentsOf: storage.snapshotURL(for: address)
        )
        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "current-location",
                    regionCode: "407",
                    observationTime: 100
                ),
                using: older407
            ),
            .rejected
        )

        XCTAssertEqual(
            try Data(contentsOf: storage.snapshotURL(for: address)),
            bytesAfterNewerWrite
        )
        XCTAssertEqual(try cachedSnapshot(for: address).regionCode, "110")
    }

    func testOlderCurrentLocationWithNewerObservationCannotRevertTownship()
        throws
    {
        let address = CurrentWeatherSnapshotAddress.currentLocation
        let older407 = try storage.beginWrite(for: address)
        let newer110 = try storage.beginWrite(for: address)

        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "current-location",
                    regionCode: "110",
                    observationTime: 100
                ),
                using: newer110
            ),
            .written
        )
        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "current-location",
                    regionCode: "407",
                    observationTime: 200
                ),
                using: older407
            ),
            .rejected
        )

        let cached = try cachedSnapshot(for: address)
        XCTAssertEqual(cached.regionCode, "110")
        XCTAssertEqual(cached.observationTime, 100)
    }

    func testSameCurrentLocationRegionUsesObservationBeforeGeneration()
        throws
    {
        let address = CurrentWeatherSnapshotAddress.currentLocation
        let older = try storage.beginWrite(for: address)
        let newer = try storage.beginWrite(for: address)

        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "current-location",
                    regionCode: "407",
                    observationTime: 100
                ),
                using: newer
            ),
            .written
        )
        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "current-location",
                    regionCode: "407",
                    observationTime: 200
                ),
                using: older
            ),
            .written
        )
        XCTAssertEqual(try cachedSnapshot(for: address).observationTime, 200)
    }

    func testSameRegionWeatherWriteRetainsNewerLocationFence() throws {
        let address = CurrentWeatherSnapshotAddress.currentLocation
        let olderWeather = try storage.beginWrite(for: address)
        let intermediateTownship = try storage.beginWrite(for: address)
        let newestSameTownship = try storage.beginWrite(for: address)

        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "current-location",
                    regionCode: "407",
                    observationTime: 100
                ),
                using: newestSameTownship
            ),
            .written
        )
        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "current-location",
                    regionCode: "407",
                    observationTime: 200
                ),
                using: olderWeather
            ),
            .written
        )
        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "current-location",
                    regionCode: "110",
                    observationTime: 300
                ),
                using: intermediateTownship
            ),
            .rejected
        )

        let cached = try cachedSnapshot(for: address)
        XCTAssertEqual(cached.regionCode, "407")
        XCTAssertEqual(cached.observationTime, 200)
    }

    func testRejectedWeatherStillAdvancesCurrentLocationFence()
        throws
    {
        let address = CurrentWeatherSnapshotAddress.currentLocation
        let initial = try storage.beginWrite(for: address)
        let intermediateTownship = try storage.beginWrite(for: address)
        let newestSameTownship = try storage.beginWrite(for: address)

        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "current-location",
                    regionCode: "407",
                    observationTime: 200
                ),
                using: initial
            ),
            .written
        )
        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "current-location",
                    regionCode: "407",
                    observationTime: 100
                ),
                using: newestSameTownship
            ),
            .rejected
        )
        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "current-location",
                    regionCode: "110",
                    observationTime: 300
                ),
                using: intermediateTownship
            ),
            .rejected
        )

        let cached = try cachedSnapshot(for: address)
        XCTAssertEqual(cached.regionCode, "407")
        XCTAssertEqual(cached.observationTime, 200)
    }

    func testSavedRegionUsesGenerationForSameObservation() throws {
        let address = CurrentWeatherSnapshotAddress.saved(
            regionCode: "407"
        )
        let older = try storage.beginWrite(for: address)
        let newer = try storage.beginWrite(for: address)

        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "region:407",
                    regionCode: "407",
                    regionName: "newer",
                    observationTime: 100
                ),
                using: newer
            ),
            .written
        )
        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "region:407",
                    regionCode: "407",
                    regionName: "older",
                    observationTime: 100
                ),
                using: older
            ),
            .rejected
        )
        XCTAssertEqual(try cachedSnapshot(for: address).regionName, "newer")
    }

    func testDifferentTargetsHaveIndependentGenerationsAndCaches()
        throws
    {
        let current = CurrentWeatherSnapshotAddress.currentLocation
        let saved = CurrentWeatherSnapshotAddress.saved(regionCode: "407")
        let currentToken = try storage.beginWrite(for: current)
        let savedToken = try storage.beginWrite(for: saved)

        XCTAssertEqual(currentToken.generation, 1)
        XCTAssertEqual(savedToken.generation, 1)
        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "current-location",
                    regionCode: "110",
                    observationTime: 100
                ),
                using: currentToken
            ),
            .written
        )
        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "region:407",
                    regionCode: "407",
                    observationTime: 100
                ),
                using: savedToken
            ),
            .written
        )
        XCTAssertEqual(try cachedSnapshot(for: current).regionCode, "110")
        XCTAssertEqual(try cachedSnapshot(for: saved).regionCode, "407")
    }

    func testPreFixSchemaFiveCacheAcceptsFirstEqualObservationWrite()
        throws
    {
        let address = CurrentWeatherSnapshotAddress.currentLocation
        try seedUncoordinatedSnapshot(
            snapshotData(
                sourceIdentifier: "current-location",
                regionCode: "407",
                observationTime: 100
            ),
            for: address
        )
        let firstCoordinatedRefresh = try storage.beginWrite(for: address)

        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "current-location",
                    regionCode: "110",
                    observationTime: 100
                ),
                using: firstCoordinatedRefresh
            ),
            .written
        )
        XCTAssertEqual(try cachedSnapshot(for: address).regionCode, "110")
    }

    func testLegacyInjectedGenerationMigratesToSidecarOnly() throws {
        let address = CurrentWeatherSnapshotAddress.currentLocation
        var legacySnapshot = try XCTUnwrap(
            JSONSerialization.jsonObject(
                with: snapshotData(
                    sourceIdentifier: "current-location",
                    regionCode: "407",
                    observationTime: 100
                )
            ) as? [String: Any]
        )
        legacySnapshot["_dpipStorageWriteGeneration"] = 3
        try seedUncoordinatedSnapshot(
            JSONSerialization.data(withJSONObject: legacySnapshot),
            for: address
        )
        let stateURL = orderingStateURL(for: address)
        try FileManager.default.createDirectory(
            at: stateURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try Data(
            "{\"schemaVersion\":1,\"lastIssuedGeneration\":5}".utf8
        ).write(to: stateURL, options: .atomic)

        let migrated = try storage.beginWrite(for: address)
        XCTAssertEqual(migrated.generation, 6)
        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "current-location",
                    regionCode: "110",
                    observationTime: 100
                ),
                using: migrated
            ),
            .written
        )

        let canonical = try XCTUnwrap(
            JSONSerialization.jsonObject(
                with: Data(contentsOf: storage.snapshotURL(for: address))
            ) as? [String: Any]
        )
        XCTAssertNil(canonical["_dpipStorageWriteGeneration"])
        let sidecar = try XCTUnwrap(
            JSONSerialization.jsonObject(
                with: Data(contentsOf: stateURL)
            ) as? [String: Any]
        )
        XCTAssertEqual(sidecar["schemaVersion"] as? Int, 2)
        let committed = try XCTUnwrap(
            sidecar["committedSnapshot"] as? [String: Any]
        )
        XCTAssertEqual(committed["snapshotGeneration"] as? Int, 6)
    }

    func testLegacyCacheAcceptsFirstValidCoordinatedWrite() throws {
        let address = CurrentWeatherSnapshotAddress.currentLocation
        var legacy = try XCTUnwrap(
            JSONSerialization.jsonObject(
                with: snapshotData(
                    sourceIdentifier: "current-location",
                    regionCode: "407",
                    observationTime: 100
                )
            ) as? [String: Any]
        )
        legacy["schemaVersion"] = 4
        legacy.removeValue(forKey: "sourceIdentifier")
        try seedUncoordinatedSnapshot(
            JSONSerialization.data(withJSONObject: legacy),
            for: address
        )
        let firstCoordinatedRefresh = try storage.beginWrite(for: address)

        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "current-location",
                    regionCode: "110",
                    observationTime: 100
                ),
                using: firstCoordinatedRefresh
            ),
            .written
        )
        XCTAssertEqual(try cachedSnapshot(for: address).regionCode, "110")
    }

    func testDeterministicInterleavingRejectsLateOlderRefresh()
        throws
    {
        let address = CurrentWeatherSnapshotAddress.currentLocation
        let older = try storage.beginWrite(for: address)
        let newer = try storage.beginWrite(for: address)
        let firstAccessBlocked = expectation(
            description: "older write is blocked before compare"
        )
        let olderFinished = expectation(description: "older write finished")
        let newerFinished = expectation(description: "newer write finished")
        let coordinator = BlockingFirstSnapshotCoordinator(
            firstAccessBlocked: firstAccessBlocked
        )
        let interleavedStorage = CurrentWeatherSnapshotStorage(
            containerURL: containerURL,
            coordinator: coordinator
        )
        let olderResult = SnapshotWriteResultBox()
        let newerResult = SnapshotWriteResultBox()

        DispatchQueue.global().async {
            olderResult.set(
                Result {
                    try interleavedStorage.replace(
                        self.snapshotData(
                            sourceIdentifier: "current-location",
                            regionCode: "407",
                            observationTime: 100
                        ),
                        using: older
                    )
                }
            )
            olderFinished.fulfill()
        }
        wait(for: [firstAccessBlocked], timeout: 2)
        DispatchQueue.global().async {
            newerResult.set(
                Result {
                    try interleavedStorage.replace(
                        self.snapshotData(
                            sourceIdentifier: "current-location",
                            regionCode: "110",
                            observationTime: 100
                        ),
                        using: newer
                    )
                }
            )
            newerFinished.fulfill()
        }
        wait(for: [newerFinished], timeout: 2)
        coordinator.releaseFirstAccess()
        wait(for: [olderFinished], timeout: 2)

        XCTAssertEqual(try newerResult.get().get(), .written)
        XCTAssertEqual(try olderResult.get().get(), .rejected)
        XCTAssertEqual(try cachedSnapshot(for: address).regionCode, "110")
    }

    func testCoordinationFailurePreservesExistingCache() throws {
        let address = CurrentWeatherSnapshotAddress.currentLocation
        let token = try storage.beginWrite(for: address)
        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "current-location",
                    regionCode: "407",
                    observationTime: 100
                ),
                using: token
            ),
            .written
        )
        let original = try Data(contentsOf: storage.snapshotURL(for: address))
        let nextToken = try storage.beginWrite(for: address)
        let failingStorage = CurrentWeatherSnapshotStorage(
            containerURL: containerURL,
            coordinator: FailingSnapshotCoordinator()
        )

        XCTAssertThrowsError(
            try failingStorage.replace(
                snapshotData(
                    sourceIdentifier: "current-location",
                    regionCode: "110",
                    observationTime: 100
                ),
                using: nextToken
            )
        )
        XCTAssertEqual(
            try Data(contentsOf: storage.snapshotURL(for: address)),
            original
        )
    }

    func testConfirmedSameTownshipFixRejectsAnOlderMoveButAcceptsNewerReading() throws {
        let address = CurrentWeatherSnapshotAddress.currentLocation
        func payload(_ code: String, _ time: Int) throws -> Data {
            try snapshotData(sourceIdentifier: "current-location", regionCode: code, observationTime: time)
        }
        let first = try storage.beginWrite(for: address)
        XCTAssertEqual(try storage.replace(payload("407", 100), using: first), .written)
        let delayed = try storage.beginWrite(for: address)
        let latest = try storage.beginWrite(for: address)
        try storage.recordCurrentLocation("407", using: latest, authorization: .init(budgetNanoseconds: 1_000_000_000))
        XCTAssertEqual(try storage.replace(payload("110", 200), using: delayed), .rejected)
        XCTAssertEqual(try storage.replace(payload("407", 200), using: delayed), .written)
        XCTAssertEqual(try cachedSnapshot(for: address).regionCode, "407")
    }

    func testCrashBeforeSnapshotReplacementFencesAllocatedTokens()
        throws
    {
        let address = CurrentWeatherSnapshotAddress.currentLocation
        let initial = try storage.beginWrite(for: address)
        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "current-location",
                    regionCode: "407",
                    observationTime: 100
                ),
                using: initial
            ),
            .written
        )
        let forecasts = ForecastSnapshotLocation.directoryURL(in: containerURL)
        try FileManager.default.createDirectory(at: forecasts, withIntermediateDirectories: true)
        let forecast = forecasts.appendingPathComponent(address.filename)
        try Data("407".utf8).write(to: forecast)
        let olderInFlight = try storage.beginWrite(for: address)
        let interrupted = try storage.beginWrite(for: address)
        let failingStorage = CurrentWeatherSnapshotStorage(
            containerURL: containerURL,
            persister: FailingNthSnapshotPersister(failAt: 2)
        )

        XCTAssertThrowsError(
            try failingStorage.replace(
                snapshotData(
                    sourceIdentifier: "current-location",
                    regionCode: "110",
                    observationTime: 50
                ),
                using: interrupted
            )
        )
        XCTAssertEqual(try cachedSnapshot(for: address).regionCode, "407")
        XCTAssertEqual(try Data(contentsOf: forecast), Data("407".utf8))

        let recovered = try storage.beginWrite(for: address)
        XCTAssertEqual(recovered.generation, 4)
        XCTAssertThrowsError(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "current-location",
                    regionCode: "407",
                    observationTime: 300
                ),
                using: olderInFlight
            )
        )
        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "current-location",
                    regionCode: "110",
                    observationTime: 50
                ),
                using: recovered
            ),
            .written
        )
        XCTAssertEqual(try cachedSnapshot(for: address).regionCode, "110")
    }

    func testRecoveryFinishesMoveAfterPayloadButBeforeLocationReceipt() throws {
        let address = CurrentWeatherSnapshotAddress.currentLocation
        let first = try storage.beginWrite(for: address)
        try storage.recordCurrentLocation("407", using: first, authorization: .init(budgetNanoseconds: 1_000_000_000))
        _ = try storage.replace(snapshotData(sourceIdentifier: "current-location", regionCode: "407",
                                             observationTime: 100), using: first)
        let move = try storage.beginWrite(for: address)
        let failing = CurrentWeatherSnapshotStorage(containerURL: containerURL,
            persister: FailingNthSnapshotPersister(failAt: 2, afterWriting: true))
        XCTAssertThrowsError(try failing.replace(snapshotData(sourceIdentifier: "current-location", regionCode: "110",
                                                             observationTime: 90), using: move))
        XCTAssertNotNil(try storage.observationForForecast(at: address))
        let identity = try WeatherPublicationFence(containerURL: containerURL).refreshIdentity(for: address)
        XCTAssertEqual(identity.locationRegion, "110")
    }

    func testHomeConfirmationReconcilesEarlierWorkerFix() throws {
        let address = CurrentWeatherSnapshotAddress.currentLocation
        let fence = WeatherPublicationFence(containerURL: containerURL)
        let a = snapshotData(sourceIdentifier: "current-location", regionCode: "407", observationTime: 200)
        let old = snapshotData(sourceIdentifier: "current-location", regionCode: "407", observationTime: 100)
        let b = snapshotData(sourceIdentifier: "current-location", regionCode: "110", observationTime: 150)
        let first = try storage.beginWrite(for: address)
        XCTAssertEqual(try storage.replace(a, using: first), .written)
        let worker = try storage.beginWrite(for: address)
        try storage.recordCurrentLocation("110", using: worker, authorization: .init(budgetNanoseconds: 2_000_000_000))
        XCTAssertNil(try storage.observationForForecast(at: address))
        let home = try storage.beginWrite(for: address)
        XCTAssertEqual(home.generation, worker.generation + 1)
        XCTAssertEqual(try storage.replace(old, using: home), .rejected)
        XCTAssertEqual(try fence.refreshIdentity(for: address).locationRegion, "407")
        XCTAssertEqual(try storage.observationForForecast(at: address)?.0.locationGeneration, home.generation)
        XCTAssertEqual(try storage.replace(b, using: worker), .rejected)
        XCTAssertEqual(try storage.loadObservation(for: address), a)

        let pending = try storage.beginWrite(for: address)
        let later = try storage.beginWrite(for: address)
        try storage.recordCurrentLocation("110", using: later, authorization: .init(budgetNanoseconds: 2_000_000_000))
        XCTAssertEqual(try storage.replace(old, using: pending), .rejected)
        XCTAssertEqual(try fence.refreshIdentity(for: address).locationRegion, "110")
        XCTAssertEqual(try storage.replace(b, using: later), .written)
        XCTAssertEqual(try storage.loadObservation(for: address), b)
    }

    func testRecoveryRestoresMatchingLocationAfterAnInterveningFailedMove() throws {
        let address = CurrentWeatherSnapshotAddress.currentLocation
        let first = try storage.beginWrite(for: address)
        try storage.recordCurrentLocation("407", using: first, authorization: .init(budgetNanoseconds: 1_000_000_000))
        _ = try storage.replace(snapshotData(sourceIdentifier: "current-location", regionCode: "407",
                                             observationTime: 100), using: first)
        let missed = try storage.beginWrite(for: address)
        try storage.recordCurrentLocation("110", using: missed, authorization: .init(budgetNanoseconds: 1_000_000_000))
        let move = try storage.beginWrite(for: address)
        let failing = CurrentWeatherSnapshotStorage(containerURL: containerURL,
            persister: FailingNthSnapshotPersister(failAt: 2, afterWriting: true))
        XCTAssertThrowsError(try failing.replace(snapshotData(sourceIdentifier: "current-location", regionCode: "407",
                                                             observationTime: 110), using: move))
        XCTAssertNotNil(try storage.observationForForecast(at: address))
        let identity = try WeatherPublicationFence(containerURL: containerURL).refreshIdentity(for: address)
        XCTAssertEqual(identity.locationRegion, "407")
    }

    func testCrashAfterSnapshotReplacementRecoversCommittedOrdering()
        throws
    {
        let address = CurrentWeatherSnapshotAddress.currentLocation
        let initial = try storage.beginWrite(for: address)
        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "current-location",
                    regionCode: "407",
                    observationTime: 100
                ),
                using: initial
            ),
            .written
        )
        let olderInFlight = try storage.beginWrite(for: address)
        let interrupted = try storage.beginWrite(for: address)
        let failingStorage = CurrentWeatherSnapshotStorage(
            containerURL: containerURL,
            persister: FailingNthSnapshotPersister(failAt: 3)
        )

        XCTAssertThrowsError(
            try failingStorage.replace(
                snapshotData(
                    sourceIdentifier: "current-location",
                    regionCode: "110",
                    observationTime: 50
                ),
                using: interrupted
            )
        )
        XCTAssertEqual(try cachedSnapshot(for: address).regionCode, "110")

        let recovered = try storage.beginWrite(for: address)
        XCTAssertEqual(recovered.generation, 4)
        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "current-location",
                    regionCode: "407",
                    observationTime: 300
                ),
                using: olderInFlight
            ),
            .rejected
        )
        XCTAssertEqual(try cachedSnapshot(for: address).regionCode, "110")
    }

    func testSidecarSnapshotMismatchFailsClosed() throws {
        let address = CurrentWeatherSnapshotAddress.currentLocation
        let initial = try storage.beginWrite(for: address)
        XCTAssertEqual(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "current-location",
                    regionCode: "407",
                    observationTime: 100
                ),
                using: initial
            ),
            .written
        )
        let inFlight = try storage.beginWrite(for: address)
        let mismatched = snapshotData(
            sourceIdentifier: "current-location",
            regionCode: "110",
            observationTime: 200
        )
        try seedUncoordinatedSnapshot(mismatched, for: address)

        XCTAssertThrowsError(
            try storage.replace(
                snapshotData(
                    sourceIdentifier: "current-location",
                    regionCode: "407",
                    observationTime: 300
                ),
                using: inFlight
            )
        )
        XCTAssertEqual(
            try Data(contentsOf: storage.snapshotURL(for: address)),
            mismatched
        )
        XCTAssertThrowsError(try storage.beginWrite(for: address))
    }

    private var storage: CurrentWeatherSnapshotStorage {
        CurrentWeatherSnapshotStorage(containerURL: containerURL)
    }

    private func snapshotData(
        sourceIdentifier: String,
        regionCode: String,
        regionName: String = "西屯區",
        observationTime: Int,
        apparentTemperature: Double? = nil
    ) -> Data {
        try! JSONEncoder().encode(
            CurrentWeatherWidgetSnapshot(
                schemaVersion: 7,
                sourceIdentifier: sourceIdentifier,
                regionCode: regionCode,
                regionName: regionName,
                observationTime: observationTime,
                stationName: "測站",
                weather: "晴",
                weatherCode: 100,
                condition: .clear,
                isNight: false,
                nextDayNightTransitionTime: 200,
                calibratedTimeOffsetMilliseconds: 0,
                temperature: 25,
                humidity: 60,
                rain: 0,
                apparentTemperature: apparentTemperature
            )
        )
    }

    private func cachedSnapshot(
        for address: CurrentWeatherSnapshotAddress
    ) throws -> CurrentWeatherWidgetSnapshot {
        try JSONDecoder().decode(
            CurrentWeatherWidgetSnapshot.self,
            from: Data(contentsOf: storage.snapshotURL(for: address))
        )
    }

    private func seedUncoordinatedSnapshot(
        _ data: Data,
        for address: CurrentWeatherSnapshotAddress
    ) throws {
        let url = storage.snapshotURL(for: address)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try data.write(to: url, options: .atomic)
    }

    private func orderingStateURL(
        for address: CurrentWeatherSnapshotAddress
    ) -> URL {
        containerURL
            .appendingPathComponent("WidgetSnapshots", isDirectory: true)
            .appendingPathComponent(
                "current-weather-ordering",
                isDirectory: true
            )
            .appendingPathComponent(address.filename + ".json")
    }
}

private enum SnapshotCoordinationTestError: Error {
    case failed
    case missingResult
}

private struct FailingSnapshotCoordinator:
    CurrentWeatherSnapshotCoordinating
{
    func coordinate<T>(
        writingItemAt url: URL,
        _ accessor: (URL) throws -> T
    ) throws -> T {
        throw SnapshotCoordinationTestError.failed
    }

    func coordinate<T>(
        deletingItemAt url: URL,
        _ accessor: (URL) throws -> T
    ) throws -> T {
        throw SnapshotCoordinationTestError.failed
    }
}

private final class BlockingFirstSnapshotCoordinator:
    CurrentWeatherSnapshotCoordinating,
    @unchecked Sendable
{
    private let lock = NSLock()
    private let firstAccessBlocked: XCTestExpectation
    private let firstAccessGate = DispatchSemaphore(value: 0)
    private var accessCount = 0

    init(firstAccessBlocked: XCTestExpectation) {
        self.firstAccessBlocked = firstAccessBlocked
    }

    func coordinate<T>(
        writingItemAt url: URL,
        _ accessor: (URL) throws -> T
    ) throws -> T {
        lock.lock()
        accessCount += 1
        let shouldBlock = accessCount == 1
        lock.unlock()

        if shouldBlock {
            firstAccessBlocked.fulfill()
            firstAccessGate.wait()
        }
        return try accessor(url)
    }

    func coordinate<T>(
        deletingItemAt url: URL,
        _ accessor: (URL) throws -> T
    ) throws -> T {
        try accessor(url)
    }

    func releaseFirstAccess() {
        firstAccessGate.signal()
    }
}

private final class SnapshotWriteResultBox: @unchecked Sendable {
    private let lock = NSLock()
    private var result: Result<CurrentWeatherSnapshotWriteResult, Error>?

    func set(
        _ result: Result<CurrentWeatherSnapshotWriteResult, Error>
    ) {
        lock.lock()
        self.result = result
        lock.unlock()
    }

    func get() throws -> Result<CurrentWeatherSnapshotWriteResult, Error> {
        lock.lock()
        defer { lock.unlock() }
        guard let result else {
            throw SnapshotCoordinationTestError.missingResult
        }
        return result
    }
}

private final class FailingNthSnapshotPersister:
    CurrentWeatherSnapshotPersisting,
    @unchecked Sendable
{
    private let lock = NSLock()
    private let failAt: Int
    private var writeCount = 0

    private let afterWriting: Bool

    init(failAt: Int, afterWriting: Bool = false) {
        self.afterWriting = afterWriting
        self.failAt = failAt
    }

    func write(_ data: Data, to url: URL) throws {
        lock.lock()
        writeCount += 1
        let shouldFail = writeCount == failAt
        lock.unlock()

        if shouldFail {
            if afterWriting { try data.write(to: url, options: .atomic) }
            throw SnapshotCoordinationTestError.failed
        }
        try data.write(to: url, options: .atomic)
    }
}

final class CurrentWeatherWidgetSnapshotWriterTests: XCTestCase {
    private var containerURL: URL!

    override func setUpWithError() throws {
        containerURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(
                UUID().uuidString,
                isDirectory: true
            )
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: containerURL)
        containerURL = nil
    }

    func testValidSavedSnapshotWritesRegionCache() throws {
        let snapshot = makeSnapshot(
            sourceIdentifier: "region:407",
            regionCode: "407"
        )

        try write(snapshot, to: .saved(regionCode: "407"))

        XCTAssertTrue(
            FileManager.default.fileExists(
                atPath: snapshotURL(
                    for: .saved(regionCode: "407")
                ).path
            )
        )
    }

    func testValidCurrentLocationSnapshotWritesCurrentCache()
        throws
    {
        let snapshot = makeSnapshot(
            sourceIdentifier: "current-location",
            regionCode: "407"
        )

        try write(snapshot, to: .currentLocation)

        XCTAssertTrue(
            FileManager.default.fileExists(
                atPath: snapshotURL(for: .currentLocation).path
            )
        )
    }

    func testSavedLocationCachesAreIndependent() throws {
        let region407 = makeSnapshot(
            sourceIdentifier: "region:407",
            regionCode: "407",
            regionName: "西屯區"
        )
        let region100 = makeSnapshot(
            sourceIdentifier: "region:100",
            regionCode: "100",
            regionName: "中正區"
        )

        try write(region407, to: .saved(regionCode: "407"))
        let region407Bytes = try Data(
            contentsOf: snapshotURL(
                for: .saved(regionCode: "407")
            )
        )
        try write(region100, to: .saved(regionCode: "100"))

        XCTAssertEqual(
            try Data(
                contentsOf: snapshotURL(
                    for: .saved(regionCode: "407")
                )
            ),
            region407Bytes
        )
        XCTAssertTrue(
            FileManager.default.fileExists(
                atPath: snapshotURL(
                    for: .saved(regionCode: "100")
                ).path
            )
        )
    }

    func testCurrentLocationCacheIsIndependentFromSavedCache()
        throws
    {
        let saved = makeSnapshot(
            sourceIdentifier: "region:407",
            regionCode: "407"
        )
        let current = makeSnapshot(
            sourceIdentifier: "current-location",
            regionCode: "407"
        )

        try write(saved, to: .saved(regionCode: "407"))
        let savedBytes = try Data(
            contentsOf: snapshotURL(
                for: .saved(regionCode: "407")
            )
        )
        try write(current, to: .currentLocation)

        XCTAssertEqual(
            try Data(
                contentsOf: snapshotURL(
                    for: .saved(regionCode: "407")
                )
            ),
            savedBytes
        )
        XCTAssertTrue(
            FileManager.default.fileExists(
                atPath: snapshotURL(for: .currentLocation).path
            )
        )
    }

    func testEncodingFailurePreservesExistingCacheBytes()
        throws
    {
        let address = CurrentWeatherSnapshotAddress.saved(
            regionCode: "407"
        )
        let valid = makeSnapshot(
            sourceIdentifier: "region:407",
            regionCode: "407"
        )

        try write(valid, to: address)
        let originalBytes = try Data(
            contentsOf: snapshotURL(for: address)
        )

        let legacy = makeSnapshot(
            schemaVersion: 4,
            sourceIdentifier: "region:407",
            regionCode: "407"
        )

        XCTAssertThrowsError(try write(legacy, to: address))
        XCTAssertEqual(
            try Data(contentsOf: snapshotURL(for: address)),
            originalBytes
        )
    }

    private var writer: CurrentWeatherWidgetSnapshotWriter {
        CurrentWeatherWidgetSnapshotWriter(
            containerURL: containerURL
        )
    }

    private func write(
        _ snapshot: CurrentWeatherWidgetSnapshot,
        to address: CurrentWeatherSnapshotAddress
    ) throws {
        try CurrentWeatherWidgetTestFixtures.write(
            snapshot,
            to: address,
            using: writer
        )
    }

    private func snapshotURL(
        for address: CurrentWeatherSnapshotAddress
    ) -> URL {
        CurrentWeatherSnapshotStorage(
            containerURL: containerURL
        ).snapshotURL(for: address)
    }

    private func makeSnapshot(
        schemaVersion: Int = 7,
        sourceIdentifier: String,
        regionCode: String,
        regionName: String = "西屯區"
    ) -> CurrentWeatherWidgetSnapshot {
        CurrentWeatherWidgetSnapshot(
            schemaVersion: schemaVersion,
            sourceIdentifier: sourceIdentifier,
            regionCode: regionCode,
            regionName: regionName,
            observationTime: 1_789_567_200,
            stationName: "西屯",
            weather: "雷雨",
            weatherCode: 214,
            condition: .thunderstorm,
            isNight: true,
            nextDayNightTransitionTime: 1_789_562_700,
            calibratedTimeOffsetMilliseconds: -300_000,
            temperature: 27.5,
            humidity: 83,
            rain: 12.5
        )
    }
}
