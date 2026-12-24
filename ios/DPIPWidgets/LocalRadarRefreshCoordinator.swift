import Foundation

struct LocalRadarRefreshResult: Sendable {
    let outcome: RadarRefreshOutcome
    let frame: LocalRadarFrame?
    let stale: Bool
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
    private var active: [UUID: Active] = [:]
    var callerCount: Int { active.values.reduce(0) { $0 + $1.flight.callerCount } }

    init(store: LocalRadarStore, transport: (any WeatherImageryHTTPTransport)? = nil,
         clock: SatelliteRefreshClock = SatelliteRefreshClock(serverClock: .shared)) {
        self.store = store
        self.transport = transport ?? WeatherImageryURLSessionTransport(requestTimeout: RadarTileClient.timeout)
        self.clock = clock
        hold = RadarServerHold(containerURL: store.containerURL)
    }

    func refresh(_ lease: LocalRadarLease, family: LocalRadarViewport.Family,
                 width: Int, height: Int) async -> LocalRadarRefreshResult {
        let deadline = clock.instant() + policy.operationDuration
        func empty(_ outcome: RadarRefreshOutcome) -> LocalRadarRefreshResult {
            .init(outcome: outcome, frame: nil, stale: false)
        }
        guard !Task.isCancelled else { return empty(.cancelled) }
        guard let town = store.town(lease),
              let view = LocalRadarViewport(township: town, fallback: false, family: family, width: width, height: height),
              view.supported else { return empty(.incompleteObservation) }
        let id = UUID()
        let key = lease.epoch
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
                let outcome = await run(lease, view: view, deadline: deadline, flight: flight)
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
        guard let cached = try? store.cached(lease, source: LocalRadarSource(view), at: now),
              let frame = try? cached.render(view) else { return empty(Task.isCancelled ? .cancelled : result) }
        let end = await clock.now()
        guard !Task.isCancelled, store.town(lease) != nil else { return empty(.cancelled) }
        guard clock.instant() < deadline else { return empty(.deadlineExceeded) }
        guard policy.accepts(frame.observation, at: end) else { return empty(.noUpdate) }
        return .init(outcome: result, frame: frame, stale: end.timeIntervalSince(frame.observation.observedAt) >= policy.freshThreshold)
    }

    private func run(_ lease: LocalRadarLease, view: LocalRadarViewport, deadline: TimeInterval,
                     flight: Flight) async -> RadarRefreshOutcome {
        func check() throws {
            try Task.checkCancellation()
            guard clock.instant() < deadline else { throw RefreshError.deadline }
        }
        do {
            try check()
            guard let writer = try store.acquire(lease) else { return .lockContention }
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
            let client = RadarTileClient(transport: RadarBudgetedTransport(base: transport, network: network))
            var outcome = RadarRefreshOutcome.noUpdate
            var record: LocalRadarObservation?
            do {
                let list = try await client.fetchObservations()
                let now = await clock.now()
                try network.checkDeadline()
                // The initiating widget may have been removed while a
                // second subscriber still owns this same acquisition.
                let owners = active[lease.epoch]?.owners ?? [:]
                guard let reader = flight.callerIDs.compactMap({ owners[$0] }).first(where: { store.town($0) != nil })
                else { throw RefreshError.obsolete }
                let cached = try store.cached(reader, source: source, at: now)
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
            let owners = active[lease.epoch]?.owners ?? [:]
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
