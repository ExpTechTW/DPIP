import Foundation

struct LocalRadarRefreshResult: Sendable {
    let outcome: RadarRefreshOutcome
    let frame: LocalRadarFrame?
    let stale: Bool
    var expired = false
}

/// Coalesce acquisitions by source epoch. A caller's own lease and crop
/// are checked again at delivery, even for a cache hit or joined flight.
actor LocalRadarRefreshCoordinator {
    private typealias Flight = WeatherImageryFlight<RadarRefreshOutcome>
    private struct Active {
        let flight: Flight
        let task: Task<Void, Never>
        var owners: [UUID: LocalRadarLease]
    }

    private let store: LocalRadarStore
    private let transport: any WeatherImageryHTTPTransport
    private let clock: SatelliteRefreshClock
    private let policy = RadarRefreshPolicy()
    private let hold: RadarServerHold
    private let validateInventory: @Sendable () async throws -> Void
    private var active: [UUID: Active] = [:]
    var callerCount: Int { active.values.reduce(0) { $0 + $1.flight.callerCount } }

    init(store: LocalRadarStore, transport: (any WeatherImageryHTTPTransport)? = nil,
         clock: SatelliteRefreshClock = SatelliteRefreshClock(serverClock: .shared),
         validateInventory: @escaping @Sendable () async throws -> Void = {}) {
        self.validateInventory = validateInventory
        self.store = store
        self.transport = transport ?? WeatherImageryURLSessionTransport(requestTimeout: RadarTileClient.timeout)
        self.clock = clock
        hold = RadarServerHold(containerURL: store.containerURL)
    }

    func refresh(_ lease: LocalRadarLease, family: LocalRadarViewport.Family,
                 width: Int, height: Int, position: RadarPosition? = nil,
                 fix: RadarFix? = nil, operationDeadline: TimeInterval? = nil) async -> LocalRadarRefreshResult {
        let deadline = min(operationDeadline ?? .infinity, clock.instant() + policy.operationDuration)
        func empty(_ outcome: RadarRefreshOutcome) -> LocalRadarRefreshResult {
            .init(outcome: outcome, frame: nil, stale: false)
        }
        guard !Task.isCancelled else { return empty(.cancelled) }
        guard clock.instant() < deadline else { return empty(.deadlineExceeded) }
        let viewport = position?.viewport(family, width: width, height: height) ?? store.town(lease).flatMap {
            LocalRadarViewport(township: $0, fallback: false, family: family, width: width, height: height)
        }
        guard lease.isCurrent == (position != nil), let view = viewport, view.supported,
              fix == nil || fix?.source == LocalRadarSource(view), store.authorized(lease, fix: fix)
        else { return empty(.incompleteObservation) }
        let id = UUID()
        let key = fix?.token ?? lease.epoch
        let flight: Flight
        let task: Task<Void, Never>
        let stream: AsyncStream<RadarRefreshOutcome>
        if let current = active[key] {
            guard let subscription = current.flight.subscribe(id) else { return empty(.lockContention) }
            flight = current.flight
            task = current.task
            stream = subscription
            active[key]?.owners[id] = lease
        } else {
            (flight, stream) = Flight.start(with: id)
            task = Task {
                let outcome = await run(lease, view: view, deadline: deadline, flight: flight, key: key, fix: fix)
                active[key] = nil
                flight.finish(outcome)
            }
            active[key] = Active(flight: flight, task: task, owners: [id: lease])
        }
        let result = await withTaskCancellationHandler {
            var iterator = stream.makeAsyncIterator()
            return await iterator.next()
        } onCancel: {
            if flight.remove(id) { task.cancel() }
        }
        active[key]?.owners[id] = nil
        guard let result, !Task.isCancelled else { return empty(.cancelled) }
        let now = await clock.now()
        guard clock.instant() < deadline else { return empty(.deadlineExceeded) }
        guard let cached = try? store.cached(lease, source: LocalRadarSource(view), at: now, fix: fix),
              let frame = try? cached.render(view) else {
            var response = empty(Task.isCancelled ? .cancelled : result)
            response.expired = store.expired(lease, source: LocalRadarSource(view), at: now, fix: fix)
            return response
        }
        let end = await clock.now()
        guard !Task.isCancelled, store.authorized(lease, fix: fix) else { return empty(.cancelled) }
        guard clock.instant() < deadline else { return empty(.deadlineExceeded) }
        guard policy.accepts(frame.observation, at: end) else { return empty(.noUpdate) }
        return .init(outcome: result, frame: frame, stale: end.timeIntervalSince(frame.observation.observedAt) >= policy.freshThreshold)
    }

    private func run(_ lease: LocalRadarLease, view: LocalRadarViewport, deadline: TimeInterval,
                     flight: Flight, key: UUID, fix: RadarFix?) async -> RadarRefreshOutcome {
        func check() throws {
            try Task.checkCancellation()
            guard clock.instant() < deadline else { throw RefreshError.deadline }
        }
        do {
            try check()
            guard let writer = try store.acquire(lease, fix: fix) else { return .lockContention }
            defer { withExtendedLifetime(writer) {} }
            let time = await clock.timelineTime()
            var state = try writer.attempt()
            if state.project(at: time) { try writer.write(state) }
            guard state.eligibleAt <= time.effective, try hold.deadline(at: time) == nil else { return .throttled }
            let source = LocalRadarSource(view)
            try check()
            guard state.reserve(at: time, interval: policy.attemptInterval) else { return .throttled }
            try writer.write(state)
            let network = WeatherImageryNetwork(clock: clock, policy: policy,
                deadline: min(deadline, clock.instant() + policy.networkDuration), serverHold: hold)
            let guarded = RadarLocationTransport(base: transport, validate: { [store] in
                if let fix, !store.hasCurrentOwner(lease, fix: fix) { throw RefreshError.obsolete }
            })
            let client = RadarTileClient(transport: RadarBudgetedTransport(base: guarded, network: network))
            var outcome = RadarRefreshOutcome.noUpdate
            var record: LocalRadarObservation?
            do {
                let list = try await client.fetchObservations()
                let now = await clock.now()
                try network.checkDeadline()
                // The initiating widget may have been removed while a
                // second subscriber still owns this same acquisition.
                let owners = active[key]?.owners ?? [:]
                guard let reader = flight.callerIDs.compactMap({ owners[$0] }).first(where: { store.authorized($0, fix: fix) })
                else { throw RefreshError.obsolete }
                let cached = try store.cached(reader, source: source, at: now, fix: fix)
                if let latest = list.last(where: { policy.accepts($0, at: now) }),
                   latest.observedAtUnixSeconds > (cached?.observation.observedAtUnixSeconds ?? 0) {
                    let tiles = try await network.tiles(grid: view.grid.tiles) {
                        try await client.fetchTile(for: latest, at: $0, grid: view.grid)
                    }
                    try network.checkDeadline()
                    record = try LocalRadarObservation(tiles: tiles, observation: latest, viewport: view, check: check)
                }
            } catch RefreshError.obsolete {
                return .noUpdate
            } catch is RadarMosaicError {
                outcome = .incompleteObservation
            } catch {
                outcome = RadarRefreshCoordinator.networkOutcome(error, requests: network.counts.requests)
                if outcome == .throttled { return outcome }
            }
            let completion = await clock.timelineTime()
            if state.finish(at: completion, retry: network.retryAfter, cancelled: outcome == .cancelled,
                            transient: outcome == .transientNetworkFailure || outcome == .deadlineExceeded,
                            first: policy.firstTransientBackoff, repeated: policy.repeatedTransientBackoff) {
                try writer.write(state)
            }
            try check()
            guard let record else { return outcome }
            try await validateInventory()
            try check()
            let owners = active[key]?.owners ?? [:]
            let saved = try writer.save(record, at: completion.effective, authorizing: owners) { [clock, policy] valid, rename in
                try flight.publishForSubscribers { ids in
                    guard !ids.isDisjoint(with: valid) else { throw RefreshError.obsolete }
                    try check()
                    let now = completion.effective.addingTimeInterval(clock.instant() - completion.instant)
                    guard policy.accepts(record.observation, at: now) else { throw RefreshError.obsolete }
                    try rename()
                }
            }
            return saved ? .refreshed : .noUpdate
        } catch is CancellationError {
            return .cancelled
        } catch RefreshError.obsolete {
            return .noUpdate
        } catch RefreshError.deadline {
            return .deadlineExceeded
        } catch {
            return .storageFailure
        }
    }
}

/// Executed inside the network permit, including for a queued retry.
private struct RadarLocationTransport: WeatherImageryHTTPTransport {
    let base: any WeatherImageryHTTPTransport
    let validate: @Sendable () throws -> Void

    func data(for request: URLRequest, maximumBytes: Int, acceptedMIMETypes: Set<String>,
              accountBytes: (@Sendable (Int) throws -> Void)?) async throws -> WeatherImageryHTTPBody {
        try validate()
        let data = try await base.data(for: request, maximumBytes: maximumBytes,
                                       acceptedMIMETypes: acceptedMIMETypes, accountBytes: accountBytes)
        try validate()
        return data
    }
}
