import Foundation
import OSLog

struct RadarRefreshPolicy: WeatherImageryNetworkPolicy {
    var attemptInterval: TimeInterval = 20 * 60
    var freshThreshold: TimeInterval = 30 * 60
    var hardExpiry: TimeInterval = 60 * 60
    var firstTransientBackoff: TimeInterval = 40 * 60
    var repeatedTransientBackoff: TimeInterval = 60 * 60
    let clockRollbackTolerance: TimeInterval = 2 * 60

    var tileConcurrency = 3
    var requestDuration = RadarTileClient.timeout
    var networkDuration: TimeInterval = 10
    var operationDuration: TimeInterval = 12
    var listBytes = WeatherImageryObservationList.maximumListBytes
    var tileBytes = WeatherImageryGrid.maximumTileBytes
    var totalBytes = 5 * 1024 * 1024
    var maximumRequests = 20
    var transientRetries = 1

    func accepts(_ observation: RadarObservation, at now: Date) -> Bool {
        let age = now.timeIntervalSince(observation.observedAt)
        return observation.sourceNode == RadarTileClient.sourceNode && age >= 0 && age < hardExpiry
    }
}

enum RadarRefreshOutcome: String, Sendable {
    case refreshed, noUpdate, throttled, lockContention, cancelled, incompleteObservation
    case transientNetworkFailure, networkFailure, storageFailure, invalidObservationList
    case deadlineExceeded, budgetExhausted
}

struct RadarRefreshDiagnostics: Sendable {
    var requests = 0
    var successfulTiles = 0
    var receivedBytes = 0
    var retries = 0
    var networkDuration: TimeInterval = 0
    var compositionDuration: TimeInterval = 0
    var totalDuration: TimeInterval = 0
}

struct RadarRefreshResult: Sendable {
    var observation: RadarStoredObservation?
    let outcome: RadarRefreshOutcome
    var diagnostics = RadarRefreshDiagnostics()
}

/// A single operation per process, with a separately owned App Group writer.
actor RadarRefreshCoordinator {
    private static let log = Logger(subsystem: "com.exptech.dpip.radar", category: "refresh")
    private typealias Flight = WeatherImageryFlight<RadarRefreshResult>

    private let store: RadarObservationStore?
    private let transport: any WeatherImageryHTTPTransport
    private let clock: SatelliteRefreshClock
    private let permits: WeatherImageryNetworkPermits
    nonisolated let policy: RadarRefreshPolicy
    private var active: (flight: Flight, task: Task<Void, Never>)?

    init(
        store: RadarObservationStore?,
        transport: (any WeatherImageryHTTPTransport)? = nil,
        clock: SatelliteRefreshClock = SatelliteRefreshClock(serverClock: .shared),
        policy: RadarRefreshPolicy = RadarRefreshPolicy(),
        permits: WeatherImageryNetworkPermits = .shared
    ) {
        self.store = store
        self.transport = transport ?? WeatherImageryURLSessionTransport(requestTimeout: policy.requestDuration)
        self.clock = clock
        self.policy = policy
        self.permits = permits
    }

    var activeCallerCount: Int { active?.flight.callerCount ?? 0 }

    func refresh() async -> RadarRefreshResult {
        if Task.isCancelled { return await cachedResult(.cancelled) }

        let id = UUID()
        let flight: Flight
        let task: Task<Void, Never>
        let stream: AsyncStream<RadarRefreshResult>
        if let active {
            guard let subscription = active.flight.subscribe(id) else {
                return await cachedResult(.lockContention)
            }
            (flight, task) = active
            stream = subscription
        } else {
            (flight, stream) = Flight.start(with: id)
            task = Task {
                let result = await run(flight)
                self.active = nil
                flight.finish(result)
                let d = result.diagnostics
                Self.log.info("""
                    outcome=\(result.outcome.rawValue, privacy: .public) requests=\(d.requests)                     tiles=\(d.successfulTiles) bytes=\(d.receivedBytes) retries=\(d.retries)                     networkMs=\(d.networkDuration * 1_000) composeMs=\(d.compositionDuration * 1_000)                     totalMs=\(d.totalDuration * 1_000)
                    """)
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

    func timelineTime() async -> (effective: Date, device: Date) {
        await clock.timelineTime()
    }

    func cachedObservation(at now: Date) -> RadarStoredObservation? {
        try? store?.loadLatest { policy.accepts($0, at: now) }
    }

    func nextEligibleRefresh(at now: Date) -> Date? {
        WeatherImageryAttemptState.nextAttempt(
            load: { try store?.loadAttemptState() }, at: now, instant: clock.instant(),
            tolerance: policy.clockRollbackTolerance
        )
    }

    private func cachedResult(_ outcome: RadarRefreshOutcome) async -> RadarRefreshResult {
        let now = await clock.now()
        return .init(observation: cachedObservation(at: now), outcome: Task.isCancelled ? .cancelled : outcome)
    }

    private func run(_ flight: Flight) async -> RadarRefreshResult {
        let started = clock.instant()
        let deadline = started + policy.operationDuration
        var diagnostics = RadarRefreshDiagnostics()
        var cached: RadarStoredObservation?

        func checkDeadline() throws {
            try Task.checkCancellation()
            guard clock.instant() < deadline else { throw RefreshError.deadline }
        }

        func perform() async throws -> RadarRefreshOutcome {
            guard let store else { return .storageFailure }
            try checkDeadline()
            let acquired: RadarObservationStore.Writer?
            do {
                acquired = try store.tryAcquireWriter()
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                // The coordination directory can fail independently of the
                // two read-only cache slots. Never recover or reserve here.
                cached = cachedObservation(at: await clock.now())
                return .storageFailure
            }
            guard let writer = acquired else {
                let now = await clock.now()
                cached = try store.loadLatest { policy.accepts($0, at: now) }
                return .lockContention
            }
            let now = await clock.now()
            cached = try store.loadLatest { policy.accepts($0, at: now) }
            try checkDeadline()
            try writer.recoverAbandonedWrites()
            var state = WeatherImageryAttemptState.read(try store.loadAttemptState())
            if state.projectRelativeDates(at: now, instant: clock.instant(), tolerance: policy.clockRollbackTolerance) {
                try writer.writeAttemptState(state.encoded())
            }
            if state.eligibleAt > now { return .throttled }

            try writer.prepareObservationWrite()
            let attemptedAt = await clock.now()
            try checkDeadline()
            state.recordedAt = attemptedAt
            state.recordedInstant = clock.instant()
            state.nextAttemptAt = attemptedAt.addingTimeInterval(policy.attemptInterval)
            state.serverRetryAt = nil
            try writer.writeAttemptState(state.encoded())

            let networkStart = clock.instant()
            let network = WeatherImageryNetwork(
                clock: clock, policy: policy, deadline: min(deadline, networkStart + policy.networkDuration),
                permits: permits
            )
            let client = RadarTileClient(transport: RadarBudgetedTransport(base: transport, network: network))
            var tiles: [RadarTile] = []
            var outcome = RadarRefreshOutcome.noUpdate
            do {
                let list = try await client.fetchObservations()
                let selectionTime = await clock.now()
                if let record = cached, !policy.accepts(record.observation, at: selectionTime) { cached = nil }
                if let latest = list.last(where: { policy.accepts($0, at: selectionTime) }),
                   latest.observedAtUnixSeconds > (cached?.observation.observedAtUnixSeconds ?? 0) {
                    // One candidate. If any tile fails, keep the last complete record.
                    tiles = try await network.tiles { try await client.fetchTile(for: latest, at: $0) }
                }
                try network.checkDeadline()
            } catch {
                tiles.removeAll()
                outcome = Self.networkOutcome(error)
            }
            diagnostics.networkDuration = clock.instant() - networkStart
            (diagnostics.requests, diagnostics.successfulTiles, diagnostics.receivedBytes, diagnostics.retries) =
                network.counts

            let downloadedAt = await clock.now()
            let mosaic: RadarMosaic?
            if tiles.isEmpty {
                mosaic = nil
            } else {
                let compositionStarted = clock.instant()
                do {
                    try checkDeadline()
                    let composed = try RadarMosaicComposer().compose(tiles)
                    try checkDeadline()
                    mosaic = composed
                } catch RefreshError.deadline {
                    mosaic = nil
                    outcome = .deadlineExceeded
                } catch is RadarMosaicError {
                    mosaic = nil
                    outcome = .incompleteObservation
                }
                tiles.removeAll()
                diagnostics.compositionDuration = clock.instant() - compositionStarted
            }

            let completedAt = await clock.now()
            let completedInstant = clock.instant()
            state.projectRelativeDates(at: completedAt, instant: completedInstant, tolerance: policy.clockRollbackTolerance)
            let priorFailures = state.failures
            if outcome == .transientNetworkFailure || outcome == .deadlineExceeded {
                state.failures = min(2, state.failures + 1)
                let delay = state.failures == 1 ? policy.firstTransientBackoff : policy.repeatedTransientBackoff
                state.nextAttemptAt = max(state.nextAttemptAt, completedAt.addingTimeInterval(delay))
            } else if outcome != .cancelled {
                state.failures = 0
            }
            let retryAfter = network.retryAfter
            if let relative = retryAfter.relative {
                let retryAt = completedAt.addingTimeInterval(relative - completedInstant)
                state.nextAttemptAt = max(state.nextAttemptAt, retryAt)
            }
            state.serverRetryAt = retryAfter.absolute
            // End network and image work at the deadline, but persist the
            // retry decision while this process still owns the writer.
            if priorFailures != state.failures || outcome == .deadlineExceeded
                || outcome == .transientNetworkFailure || retryAfter.relative != nil || retryAfter.absolute != nil {
                try writer.writeAttemptState(state.encoded())
            }

            guard let mosaic else { return outcome }
            try checkDeadline()
            guard policy.accepts(mosaic.observation, at: completedAt) else { return .noUpdate }
            let saved = try writer.save(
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
            guard saved else { return .noUpdate }
            cached = .init(observation: mosaic.observation, downloadCompletedAt: downloadedAt,
                           committedAt: completedAt, png: mosaic.png, imagery: mosaic.imagery)
            return .refreshed
        }

        let outcome: RadarRefreshOutcome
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
        if let record = cached, !policy.accepts(record.observation, at: now) { cached = nil }
        diagnostics.totalDuration = clock.instant() - started
        return .init(observation: cached, outcome: outcome, diagnostics: diagnostics)
    }

    private static func networkOutcome(_ error: Error) -> RadarRefreshOutcome {
        if Task.isCancelled || error is CancellationError { return .cancelled }
        switch error {
        case RefreshError.deadline: return .deadlineExceeded
        case RefreshError.budget, WeatherImageryTileError.responseTooLarge: return .budgetExhausted
        case WeatherImageryTileError.invalidObservationList: return .invalidObservationList
        case RadarTileError.invalidImage, WeatherImageryTileError.unexpectedContentType,
             WeatherImageryTileError.httpStatus(404), WeatherImageryTileError.httpStatus(410),
             WeatherImageryTileError.httpRetryAfter(status: 404, value: _, responseDate: _),
             WeatherImageryTileError.httpRetryAfter(status: 410, value: _, responseDate: _):
            return .incompleteObservation
        case RefreshError.retryDeferred: return .transientNetworkFailure
        default: return WeatherImageryNetwork.isTransient(error) ? .transientNetworkFailure : .networkFailure
        }
    }
}

private struct RadarBudgetedTransport: WeatherImageryHTTPTransport {
    let base: any WeatherImageryHTTPTransport
    let network: WeatherImageryNetwork

    func data(
        for request: URLRequest, maximumBytes: Int, acceptedMIMETypes: Set<String>,
        accountBytes: (@Sendable (Int) throws -> Void)?
    ) async throws -> WeatherImageryHTTPBody {
        try await network.data(
            for: request, maximumBytes: maximumBytes, isList: acceptedMIMETypes.contains("application/json"),
            bodySize: { $0.data.count }
        ) {
            try await base.data(for: $0, maximumBytes: $1, acceptedMIMETypes: acceptedMIMETypes, accountBytes: $2)
        }
    }
}
