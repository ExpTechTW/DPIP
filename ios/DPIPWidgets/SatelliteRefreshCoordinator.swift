import Darwin
import Foundation
import OSLog

struct SatelliteRefreshPolicy: Sendable {
    var attemptInterval: TimeInterval = 20 * 60
    var firstTransientBackoff: TimeInterval = 40 * 60
    var repeatedTransientBackoff: TimeInterval = 60 * 60
    var negativeCacheInterval: TimeInterval = 20 * 60
    var futureTolerance: TimeInterval = 2 * 60
    var hardExpiry: TimeInterval = 120 * 60
    var tileConcurrency = 3
    var requestDuration = SatelliteTileClient.requestTimeout
    var networkDuration: TimeInterval = 10
    var operationDuration: TimeInterval = 12
    var listBytes = SatelliteTileClient.maximumListBytes
    var tileBytes = SatelliteTileGrid.maximumTileBytes
    var totalBytes = 5 * 1024 * 1024
    var maximumRequests = 20
    var transientRetries = 1

    func accepts(_ observation: SatelliteObservation, at now: Date) -> Bool {
        let age = now.timeIntervalSince(observation.observedAt)
        return age >= -futureTolerance && age < hardExpiry
    }
}

struct SatelliteRefreshClock: Sendable {
    let timelineTime: @Sendable () async -> (effective: Date, device: Date)
    let instant: @Sendable () -> TimeInterval
    let sleep: @Sendable (TimeInterval) async throws -> Void

    // This clock advances during system sleep and is shared by processes on
    // the same boot. It is independent of device and server time corrections.
    private static func elapsedSeconds() -> TimeInterval {
        TimeInterval(clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)) / 1_000_000_000
    }

    init(
        now: @escaping @Sendable () async -> Date,
        deviceNow: (@Sendable () -> Date)? = nil,
        instant: @escaping @Sendable () -> TimeInterval = { Self.elapsedSeconds() },
        sleep: (@Sendable (TimeInterval) async throws -> Void)? = nil
    ) {
        self.init(timelineTime: {
            let effective = await now()
            return (effective, deviceNow?() ?? effective)
        }, instant: instant, sleep: sleep)
    }

    private init(
        timelineTime: @escaping @Sendable () async -> (effective: Date, device: Date),
        instant: @escaping @Sendable () -> TimeInterval = { Self.elapsedSeconds() },
        sleep: (@Sendable (TimeInterval) async throws -> Void)? = nil
    ) {
        self.timelineTime = timelineTime
        self.instant = instant
        self.sleep = sleep ?? { deadline in
            let remaining = max(0, deadline - instant())
            try await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000))
        }
    }

    /// Use DPIP's current calibration (or its device-time fallback). Time
    /// synchronization has its own network work and stays outside refresh.
    init(serverClock: WidgetServerClock) {
        self.init(timelineTime: {
            let sample = await serverClock.currentWeatherSnapshotTime()
            let effective = Date(timeIntervalSince1970: TimeInterval(sample.calibratedNowUnixMilliseconds) / 1_000)
            let offset = TimeInterval(sample.calibratedTimeOffsetMilliseconds) / 1_000
            return (effective, effective.addingTimeInterval(-offset))
        })
    }

    func now() async -> Date { await timelineTime().effective }
}

enum SatelliteRefreshOutcome: String, Sendable {
    case refreshed, noUpdate, throttled, lockContention, cancelled, incompleteObservation
    case transientNetworkFailure, networkFailure, storageFailure, invalidObservationList
    case deadlineExceeded, budgetExhausted
}

struct SatelliteRefreshDiagnostics: Sendable {
    var cacheHit = false
    var candidate: SatelliteObservation?
    var requests = 0
    var successfulTiles = 0
    var receivedBytes = 0
    var retries = 0
    var usedFallback = false
    var networkDuration = TimeInterval.zero
    var compositionDuration = TimeInterval.zero
    var storageDuration = TimeInterval.zero
    var totalDuration = TimeInterval.zero
}

struct SatelliteRefreshResult: Sendable {
    let observation: SatelliteStoredObservation?
    let outcome: SatelliteRefreshOutcome
    let nextEligibleRefresh: Date?
    let diagnostics: SatelliteRefreshDiagnostics
}

protocol SatelliteRefreshStorage: Sendable {
    func loadLatest(accepting: (SatelliteObservation) -> Bool) throws -> SatelliteStoredObservation?
    func tryAcquireWriter() throws -> SatelliteObservationStore.Writer?
    func loadAttemptState() throws -> Data?
}

extension SatelliteObservationStore: SatelliteRefreshStorage {}

/// Share one coordinator instance across widget families. Separate instances
/// and processes still serialize via the App Group writer lock.
actor SatelliteRefreshCoordinator {
    private static let log = Logger(subsystem: "com.exptech.dpip.satellite", category: "refresh")

    private let store: (any SatelliteRefreshStorage)?
    private let transport: any SatelliteHTTPTransport
    private let clock: SatelliteRefreshClock
    nonisolated let policy: SatelliteRefreshPolicy
    private var active: (flight: Flight, task: Task<Void, Never>)?

    init(
        store: (any SatelliteRefreshStorage)?,
        transport: (any SatelliteHTTPTransport)? = nil,
        clock: SatelliteRefreshClock = SatelliteRefreshClock(serverClock: .shared),
        policy: SatelliteRefreshPolicy = SatelliteRefreshPolicy()
    ) {
        self.store = store
        self.transport = transport ?? SatelliteURLSessionTransport(requestTimeout: policy.requestDuration)
        self.clock = clock
        self.policy = policy
    }

    func refresh() async -> SatelliteRefreshResult {
        if Task.isCancelled { return await cachedResult(.cancelled) }

        let id = UUID()
        let flight: Flight
        let task: Task<Void, Never>
        let stream: AsyncStream<SatelliteRefreshResult>
        if let active {
            guard let subscription = active.flight.subscribe(id) else {
                // The cancelled worker still owns the writer while it drains.
                // A fresh caller can use the cache without waiting for that work.
                return await cachedResult(.lockContention)
            }
            (flight, task) = active
            stream = subscription
        } else {
            (flight, stream) = Flight.start(with: id)
            let context = Context(store: store, transport: transport, clock: clock, policy: policy, flight: flight)
            task = Task {
                let result = await context.run()
                self.active = nil
                flight.finish(result)
                Self.logResult(result)
            }
            active = (flight, task)
        }

        let result = await withTaskCancellationHandler {
            var iterator = stream.makeAsyncIterator()
            return await iterator.next()
        } onCancel: {
            if flight.remove(id) { task.cancel() }
        }
        return if let result, !Task.isCancelled { result } else { await cachedResult(.cancelled) }
    }

    var activeCallerCount: Int { active?.flight.callerCount ?? 0 }

    func timelineTime() async -> (effective: Date, device: Date) {
        await clock.timelineTime()
    }

    func timelineSchedule() async -> (effective: Date, device: Date, next: Date?) {
        // No second actor hop between the wall sample and elapsed-time projection.
        let time = await clock.timelineTime()
        return (time.effective, time.device, nextEligibleRefresh(at: time.effective))
    }

    private func nextEligibleRefresh(at now: Date) -> Date? {
        AttemptState.nextAttempt(in: store, at: now, instant: clock.instant(), tolerance: policy.futureTolerance)
    }

    func cachedObservation(at now: Date) -> SatelliteStoredObservation? {
        try? store?.loadLatest { policy.accepts($0, at: now) }
    }

    private func cachedResult(_ outcome: SatelliteRefreshOutcome) async -> SatelliteRefreshResult {
        let now = await clock.now()
        let cached = cachedObservation(at: now)
        let result = Task.isCancelled ? SatelliteRefreshOutcome.cancelled : outcome
        Self.log.debug("Refresh caller outcome=\(result.rawValue, privacy: .public)")
        let next = nextEligibleRefresh(at: now)
        return .init(observation: cached, outcome: result, nextEligibleRefresh: next,
                     diagnostics: .init(cacheHit: cached != nil))
    }

    private static func logResult(_ result: SatelliteRefreshResult) {
        let d = result.diagnostics
        let timestamp = (d.candidate ?? result.observation?.observation)?.observedAtUnixSeconds ?? 0
        log.info("""
            outcome=\(result.outcome.rawValue, privacy: .public) observation=\(timestamp, privacy: .public) \
            cacheHit=\(d.cacheHit, privacy: .public) requests=\(d.requests, privacy: .public) \
            tiles=\(d.successfulTiles, privacy: .public) bytes=\(d.receivedBytes, privacy: .public) \
            retries=\(d.retries, privacy: .public) fallback=\(d.usedFallback, privacy: .public) \
            networkMs=\(d.networkDuration * 1_000, privacy: .public) \
            compositionMs=\(d.compositionDuration * 1_000, privacy: .public) \
            storageMs=\(d.storageDuration * 1_000, privacy: .public) \
            totalMs=\(d.totalDuration * 1_000, privacy: .public)
            """)
    }

    /// Cancellation removes only the calling subscriber, synchronously.
    /// The final subscriber owns cancellation of the shared worker. The same
    /// mutex orders last-subscriber cancellation and the atomic rename.
    private final class Flight: @unchecked Sendable {
        private let lock = NSLock()
        private var subscribers: [UUID: AsyncStream<SatelliteRefreshResult>.Continuation] = [:]
        private var closed = false

        var callerCount: Int { lock.withLock { subscribers.count } }

        static func start(with id: UUID) -> (Flight, AsyncStream<SatelliteRefreshResult>) {
            let flight = Flight()
            return (flight, flight.makeSubscription(id))
        }

        func subscribe(_ id: UUID) -> AsyncStream<SatelliteRefreshResult>? {
            lock.withLock {
                closed ? nil : makeSubscription(id)
            }
        }

        private func makeSubscription(_ id: UUID) -> AsyncStream<SatelliteRefreshResult> {
            let pair = AsyncStream<SatelliteRefreshResult>.makeStream(bufferingPolicy: .bufferingNewest(1))
            subscribers[id] = pair.continuation
            return pair.stream
        }

        func remove(_ id: UUID) -> Bool {
            let (continuation, last) = lock.withLock {
                let continuation = subscribers.removeValue(forKey: id)
                let last = !closed && subscribers.isEmpty
                if last { closed = true }
                return (continuation, last)
            }
            continuation?.finish()
            return last
        }

        func finish(_ result: SatelliteRefreshResult) {
            let continuations = lock.withLock {
                closed = true
                let continuations = Array(subscribers.values)
                subscribers.removeAll()
                return continuations
            }
            for continuation in continuations {
                continuation.yield(result)
                continuation.finish()
            }
        }

        func publish(_ body: () throws -> Void) throws {
            try lock.withLock {
                guard !subscribers.isEmpty else { throw CancellationError() }
                try body()
            }
        }
    }

    private struct Context: Sendable {
        let store: (any SatelliteRefreshStorage)?
        let transport: any SatelliteHTTPTransport
        let clock: SatelliteRefreshClock
        let policy: SatelliteRefreshPolicy
        let flight: Flight

        func run() async -> SatelliteRefreshResult {
            let started = clock.instant()
            let deadline = started + policy.operationDuration
            var diagnostics = SatelliteRefreshDiagnostics()
            var cached: SatelliteStoredObservation?

            func measureStorage<T>(_ body: () throws -> T) rethrows -> T {
                let start = clock.instant()
                defer { diagnostics.storageDuration += (clock.instant() - start) }
                return try body()
            }

            func read(_ store: any SatelliteRefreshStorage) async throws {
                let now = await clock.now()
                cached = try measureStorage { try store.loadLatest { policy.accepts($0, at: now) } }
                diagnostics.cacheHit = cached != nil
            }

            func checkDeadline() throws {
                try Task.checkCancellation()
                guard clock.instant() < deadline else { throw RefreshError.deadline }
            }

            func perform() async throws -> SatelliteRefreshOutcome {
                guard let store else { return .storageFailure }
                try await read(store)
                try checkDeadline()
                guard let writer = try measureStorage({ try store.tryAcquireWriter() }) else {
                    try await read(store)
                    return .lockContention
                }

                // The initial read can race a different writer's publication.
                try await read(store)
                try checkDeadline()
                let now = await clock.now()
                var state = try measureStorage {
                    try writer.recoverAbandonedWrites()
                    return try AttemptState.read(from: store)
                }
                if state.projectRelativeDates(at: now, instant: clock.instant(), tolerance: policy.futureTolerance) {
                    try measureStorage { try state.write(to: writer) }
                }
                if state.eligibleAt > now { return .throttled }

                try measureStorage { try writer.prepareObservationWrite() }
                try checkDeadline()
                let attemptAt = await clock.now()
                try checkDeadline()
                let attemptInstant = clock.instant()
                state.projectRelativeDates(at: attemptAt, instant: attemptInstant, tolerance: policy.futureTolerance)
                state.missing = state.missing.filter { $0.value > attemptAt }
                state.recordedAt = attemptAt
                state.recordedInstant = attemptInstant
                state.nextAttemptAt = attemptAt.addingTimeInterval(policy.attemptInterval)
                state.serverRetryAt = nil
                // Persist the attempt before any network traffic, including
                // when this process is terminated before recording the result.
                try measureStorage { try state.write(to: writer) }
                try checkDeadline()

                let networkStart = clock.instant()
                let network = Network(
                    base: transport, clock: clock, policy: policy,
                    deadline: min(deadline, networkStart + policy.networkDuration)
                )
                let client = SatelliteTileClient(transport: network)
                let previousFailures = state.failures
                var missing: [Int64] = []
                var tiles: [SatelliteTile] = []
                var outcome = SatelliteRefreshOutcome.noUpdate
                do {
                    let list = try await client.fetchObservations()
                    let selectionTime = await clock.now()
                    if let record = cached, !policy.accepts(record.observation, at: selectionTime) { cached = nil }
                    let newestCached = cached?.observation.observedAtUnixSeconds ?? 0
                    let candidates = list.reversed().filter {
                        policy.accepts($0, at: selectionTime) && $0.observedAtUnixSeconds > newestCached
                    }
                    if let newest = candidates.first {
                        diagnostics.candidate = newest
                        let newestIsKnownMissing = state.missing[newest.observedAtUnixSeconds] != nil
                        if !newestIsKnownMissing {
                            do {
                                tiles = try await network.tiles(for: newest, using: client)
                            } catch where Self.isMissing(error) {
                                missing.append(newest.observedAtUnixSeconds)
                            }
                        }
                        if tiles.isEmpty {
                            outcome = .incompleteObservation
                            if cached == nil, let previous = candidates.dropFirst().first,
                               state.missing[previous.observedAtUnixSeconds] == nil,
                               network.canAttemptFallback {
                                diagnostics.usedFallback = true
                                diagnostics.candidate = previous
                                do {
                                    tiles = try await network.tiles(for: previous, using: client)
                                } catch where Self.isMissing(error) {
                                    missing.append(previous.observedAtUnixSeconds)
                                }
                            }
                        }
                    }
                    try network.checkDeadline()
                } catch {
                    outcome = Self.networkOutcome(error)
                }
                diagnostics.networkDuration = clock.instant() - networkStart
                (diagnostics.requests, diagnostics.successfulTiles, diagnostics.receivedBytes, diagnostics.retries) =
                    network.counts

                var mosaic: SatelliteMosaic?
                let downloadedAt = await clock.now()
                if !tiles.isEmpty && outcome != .deadlineExceeded && outcome != .cancelled {
                    let composeStart = clock.instant()
                    do {
                        try checkDeadline()
                        let composed = try SatelliteMosaicComposer().compose(tiles)
                        try checkDeadline()
                        mosaic = composed
                        outcome = .noUpdate
                    } catch {
                        outcome = (error is SatelliteMosaicError) ? .incompleteObservation : Self.networkOutcome(error)
                    }
                    diagnostics.compositionDuration = clock.instant() - composeStart
                }

                let completedAt = await clock.now()
                let completedInstant = clock.instant()
                state.projectRelativeDates(at: completedAt, instant: completedInstant,
                                           tolerance: policy.futureTolerance)
                for observation in missing {
                    state.missing[observation] = completedAt.addingTimeInterval(policy.negativeCacheInterval)
                }
                if outcome == .transientNetworkFailure || outcome == .deadlineExceeded {
                    state.failures = min(2, state.failures + 1)
                    let delay = state.failures == 1 ? policy.firstTransientBackoff : policy.repeatedTransientBackoff
                    state.nextAttemptAt = max(state.nextAttemptAt, completedAt.addingTimeInterval(delay))
                } else if outcome != .cancelled {
                    state.failures = 0
                }
                let retryAfter = network.retryAfter
                if let retryAfter = retryAfter.relative {
                    let deadline = completedAt.addingTimeInterval(retryAfter - completedInstant)
                    state.nextAttemptAt = max(state.nextAttemptAt, deadline)
                }
                state.serverRetryAt = retryAfter.absolute
                // The attempt reservation already survives cancellation. Only
                // write again when there is a recovery decision to persist.
                let stateChanged = !missing.isEmpty || retryAfter.relative != nil || retryAfter.absolute != nil
                    || state.failures != previousFailures
                    || outcome == .transientNetworkFailure || outcome == .deadlineExceeded
                // The deadline ends transfers and image publication. The writer
                // still owns this attempt and its already received server hold.
                if stateChanged {
                    try measureStorage { try state.write(to: writer) }
                }

                guard let mosaic else { return outcome }
                try checkDeadline()
                guard policy.accepts(mosaic.observation, at: completedAt) else { return .noUpdate }

                let saved = try measureStorage {
                    try writer.save(
                        mosaic, downloadCompletedAt: downloadedAt, committedAt: completedAt,
                        accepting: { policy.accepts($0, at: completedAt) }
                    ) { rename in
                        try flight.publish {
                            try checkDeadline()
                            let commitTime = completedAt.addingTimeInterval(clock.instant() - completedInstant)
                            guard policy.accepts(mosaic.observation, at: commitTime) else { throw RefreshError.obsolete }
                            try rename()
                        }
                    }
                }
                guard saved else {
                    try await read(store)
                    return .noUpdate
                }
                cached = .init(observation: mosaic.observation, downloadCompletedAt: downloadedAt,
                               committedAt: completedAt, png: mosaic.png, imagery: mosaic.imagery)
                return .refreshed
            }

            let outcome: SatelliteRefreshOutcome
            do {
                outcome = try await perform()
            } catch is CancellationError {
                outcome = .cancelled
            } catch RefreshError.deadline {
                outcome = .deadlineExceeded
            } catch RefreshError.obsolete {
                outcome = .noUpdate
            } catch {
                outcome = .storageFailure
            }
            let now = await clock.now()
            if let value = cached, !policy.accepts(value.observation, at: now) { cached = nil }
            diagnostics.totalDuration = clock.instant() - started
            let next = AttemptState.nextAttempt(in: store, at: now, instant: clock.instant(),
                                                tolerance: policy.futureTolerance)
            return .init(observation: cached, outcome: outcome, nextEligibleRefresh: next,
                         diagnostics: diagnostics)
        }

        private static func isMissing(_ error: Error) -> Bool {
            switch error as? SatelliteTileError {
            case .missingTile, .httpStatus(404), .httpStatus(410),
                 .httpRetryAfter(status: 404, value: _, responseDate: _),
                 .httpRetryAfter(status: 410, value: _, responseDate: _):
                true
            default:
                false
            }
        }

        private static func networkOutcome(_ error: Error) -> SatelliteRefreshOutcome {
            if Task.isCancelled || error is CancellationError { return .cancelled }
            switch error {
            case RefreshError.deadline: return .deadlineExceeded
            case RefreshError.budget, SatelliteTileError.responseTooLarge: return .budgetExhausted
            case SatelliteTileError.invalidObservationList: return .invalidObservationList
            case SatelliteTileError.unexpectedContentType, SatelliteTileError.missingTile: return .incompleteObservation
            case RefreshError.retryDeferred: return .transientNetworkFailure
            default: return Network.isTransient(error) ? .transientNetworkFailure : .networkFailure
            }
        }
    }
}

private enum RefreshError: Error {
    case deadline, requestTimedOut, budget, obsolete, retryDeferred
}

private struct AttemptState: Codable {
    var nextAttemptAt = Date.distantPast
    var failures = 0
    var missing: [Int64: Date] = [:]
    var recordedAt: Date?
    var recordedInstant: TimeInterval?
    var serverRetryAt: Date?

    var eligibleAt: Date { max(nextAttemptAt, serverRetryAt ?? .distantPast) }

    /// Project local deadlines onto the current wall clock without moving
    /// an absolute server deadline. Legacy records and detected uptime resets
    /// use the wall clock, with the existing rollback safeguard.
    @discardableResult
    mutating func projectRelativeDates(at now: Date, instant: TimeInterval, tolerance: TimeInterval) -> Bool {
        guard let recordedAt else { return false }
        let wallElapsed = now.timeIntervalSince(recordedAt)
        let elapsed: TimeInterval
        let needsNewAnchor: Bool
        if let recordedInstant, instant >= recordedInstant {
            elapsed = instant - recordedInstant
            needsNewAnchor = false
        } else {
            elapsed = wallElapsed < -tolerance ? 0 : wallElapsed
            needsNewAnchor = true
        }
        let shift = wallElapsed - elapsed
        if shift != 0 {
            nextAttemptAt.addTimeInterval(shift)
            missing = missing.mapValues { $0.addingTimeInterval(shift) }
        }
        self.recordedAt = now
        recordedInstant = instant
        return needsNewAnchor
    }

    static func nextAttempt(in store: (any SatelliteRefreshStorage)?, at now: Date,
                            instant: TimeInterval, tolerance: TimeInterval) -> Date? {
        guard let store, var state = try? read(from: store), state.eligibleAt != .distantPast else { return nil }
        state.projectRelativeDates(at: now, instant: instant, tolerance: tolerance)
        return state.eligibleAt
    }

    static func read(from store: any SatelliteRefreshStorage) throws -> Self {
        guard let data = try store.loadAttemptState(),
              let state = try? JSONDecoder().decode(Self.self, from: data),
              (0...2).contains(state.failures), state.missing.count <= 32 else { return Self() }
        return state
    }

    mutating func write(to writer: SatelliteObservationStore.Writer) throws {
        if missing.count > 32 {
            missing = Dictionary(uniqueKeysWithValues: missing.sorted { $0.value > $1.value }.prefix(32).map {
                ($0.key, $0.value)
            })
        }
        try writer.writeAttemptState(JSONEncoder().encode(self))
    }
}

/// A single ledger spans the list, both candidate grids, and the one retry.
private final class Network: SatelliteHTTPTransport, @unchecked Sendable {
    private let base: any SatelliteHTTPTransport
    private let clock: SatelliteRefreshClock
    private let policy: SatelliteRefreshPolicy
    private let deadline: TimeInterval
    private let lock = NSLock()
    private var requests = 0
    private var bytes = 0
    private var successfulTiles = 0
    private var retries = 0
    private var retryUntil: (relative: TimeInterval?, absolute: Date?) = (nil, nil)

    init(
        base: any SatelliteHTTPTransport, clock: SatelliteRefreshClock, policy: SatelliteRefreshPolicy,
        deadline: TimeInterval
    ) {
        self.base = base
        self.clock = clock
        self.policy = policy
        self.deadline = deadline
    }

    var counts: (requests: Int, tiles: Int, bytes: Int, retries: Int) {
        lock.withLock { (requests, successfulTiles, bytes, retries) }
    }

    var retryAfter: (relative: TimeInterval?, absolute: Date?) { lock.withLock { retryUntil } }

    private var hasRetryAfter: Bool { retryUntil.relative != nil || retryUntil.absolute != nil }

    var canAttemptFallback: Bool {
        guard !Task.isCancelled, clock.instant() + policy.requestDuration <= deadline else { return false }
        return lock.withLock {
            policy.maximumRequests - requests >= SatelliteTileGrid.coordinates.count
                && bytes < policy.totalBytes && !hasRetryAfter
        }
    }

    func checkDeadline() throws {
        try Task.checkCancellation()
        guard clock.instant() < deadline else { throw RefreshError.deadline }
    }

    func tiles(for observation: SatelliteObservation, using client: SatelliteTileClient) async throws -> [SatelliteTile] {
        let grid = SatelliteTileGrid.coordinates
        return try await withThrowingTaskGroup(of: SatelliteTile.self) { group in
            defer { group.cancelAll() }
            var remaining = grid.makeIterator()
            func enqueue(_ coordinate: SatelliteTileCoordinate) {
                group.addTask {
                    let tile = try await client.fetchTile(for: observation, at: coordinate)
                    self.lock.withLock { self.successfulTiles += 1 }
                    return tile
                }
            }

            for coordinate in grid.prefix(max(1, policy.tileConcurrency)) {
                enqueue(coordinate)
                _ = remaining.next()
            }
            var tiles: [SatelliteTile] = []
            while let tile = try await group.next() {
                tiles.append(tile)
                if let coordinate = remaining.next() {
                    try checkDeadline()
                    enqueue(coordinate)
                }
            }
            return tiles
        }
    }

    func data(
        for request: URLRequest,
        maximumBytes: Int,
        mimeType: String,
        accountBytes: (@Sendable (Int) throws -> Void)?
    ) async throws -> Data {
        let limit = min(maximumBytes, mimeType == "application/json" ? policy.listBytes : policy.tileBytes)
        try checkDeadline()
        _ = try reserveRequest(retry: false)
        do {
            return try await transfer(request, limit: limit, mimeType: mimeType)
        } catch {
            try checkDeadline()
            guard Self.httpStatus(error) != 429, Self.isTransient(error), try reserveRequest(retry: true) else {
                throw error
            }
            return try await transfer(request, limit: limit, mimeType: mimeType)
        }
    }

    private func reserveRequest(retry: Bool) throws -> Bool {
        try lock.withLock {
            if retry, hasRetryAfter || retries >= min(1, policy.transientRetries)
                || requests >= policy.maximumRequests || bytes >= policy.totalBytes {
                return false
            }
            guard !hasRetryAfter else { throw RefreshError.retryDeferred }
            guard requests < policy.maximumRequests, bytes < policy.totalBytes else { throw RefreshError.budget }
            requests += 1
            if retry { retries += 1 }
            return true
        }
    }

    private func transfer(_ request: URLRequest, limit: Int, mimeType: String) async throws -> Data {
        let start = clock.instant()
        let requestDeadline = min(deadline, start + policy.requestDuration)
        let remaining = requestDeadline - start
        guard remaining > .zero else { throw RefreshError.deadline }
        var boundedRequest = request
        boundedRequest.timeoutInterval = remaining
        let timedRequest = boundedRequest

        return try await withThrowingTaskGroup(of: Data.self) { group in
            defer { group.cancelAll() }
            group.addTask {
                do {
                    try self.checkDeadline()
                    guard self.clock.instant() < requestDeadline else { throw RefreshError.requestTimedOut }
                    let data = try await self.base.data(
                        for: timedRequest, maximumBytes: limit, mimeType: mimeType,
                        accountBytes: { try self.account($0) }
                    )
                    try Task.checkCancellation()
                    guard self.clock.instant() < requestDeadline else { throw RefreshError.requestTimedOut }
                    guard data.count <= limit else { throw SatelliteTileError.responseTooLarge }
                    return data
                } catch {
                    // Record the header in the transport child before group
                    // cancellation or a sibling tile can hide the response.
                    if case SatelliteTileError.httpRetryAfter(_, let value, let responseDate) = error {
                        await self.recordRetryAfter(value, responseDate: responseDate)
                    }
                    throw error
                }
            }
            group.addTask {
                try await self.clock.sleep(requestDeadline)
                throw RefreshError.requestTimedOut
            }
            guard let result = try await group.next() else { throw CancellationError() }
            return result
        }
    }

    private func account(_ count: Int) throws {
        try Task.checkCancellation()
        try lock.withLock {
            let accepted = min(count, policy.totalBytes - bytes)
            bytes += accepted
            guard count == accepted else { throw RefreshError.budget }
        }
    }

    private static func httpStatus(_ error: Error) -> Int? {
        switch error as? SatelliteTileError {
        case .httpStatus(let status), .httpRetryAfter(let status, _, _): status
        default: nil
        }
    }

    static func isTransient(_ error: Error) -> Bool {
        if let status = httpStatus(error) {
            return status == 408 || status == 429 || (500...599).contains(status)
        }
        switch error {
        case RefreshError.requestTimedOut:
            return true
        case let error as URLError:
            return [.timedOut, .cannotFindHost, .cannotConnectToHost, .networkConnectionLost,
                    .dnsLookupFailed, .notConnectedToInternet, .resourceUnavailable].contains(error.code)
        default:
            return false
        }
    }

    private func recordRetryAfter(_ value: String, responseDate: String?) async {
        // Charge parsing and subsequent clock reads against the server delay.
        let received = clock.instant()
        let field = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if !field.isEmpty, field.utf8.allSatisfy({ (48...57).contains($0) }), let seconds = UInt64(field) {
            recordRetryDelay(TimeInterval(seconds), received: received)
            return
        }
        guard let date = Self.httpDate(field) else { return }
        if let responseDate = responseDate.flatMap(Self.httpDate) {
            // Both headers came from the server's clock. Keep the resulting
            // delay even if the device clock is wrong or is corrected later.
            recordRetryDelay(date.timeIntervalSince(responseDate), received: received)
        } else if date > (await clock.now()) {
            lock.withLock { retryUntil.absolute = max(retryUntil.absolute ?? date, date) }
        }
    }

    private func recordRetryDelay(_ seconds: TimeInterval, received: TimeInterval) {
        guard seconds > 0 else { return }
        let until = received + seconds
        lock.withLock { retryUntil.relative = max(retryUntil.relative ?? until, until) }
    }

    private static func httpDate(_ field: String) -> Date? {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        // IMF-fixdate and the two obsolete HTTP date formats recipients accept.
        for format in ["EEE, dd MMM yyyy HH:mm:ss 'GMT'", "EEEE, dd-MMM-yy HH:mm:ss 'GMT'",
                       "EEE MMM d HH:mm:ss yyyy"] {
            formatter.dateFormat = format
            if let date = formatter.date(from: field) { return date }
        }
        return nil
    }
}
