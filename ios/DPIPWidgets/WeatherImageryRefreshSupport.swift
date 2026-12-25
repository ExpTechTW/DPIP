import Foundation

protocol WeatherImageryNetworkPolicy: Sendable {
    var tileConcurrency: Int { get }
    var requestDuration: TimeInterval { get }
    var listBytes: Int { get }
    var tileBytes: Int { get }
    var totalBytes: Int { get }
    var maximumRequests: Int { get }
    var transientRetries: Int { get }
}

/// FIFO admission is local to this process. Other processes have independent
/// transfer pools; the separate App Group locks serialize only same-product writers.
actor WeatherImageryNetworkPermits {
    static let shared = WeatherImageryNetworkPermits()
    private let capacity: Int
    private var inUse = 0
    private var waiters: [(id: UUID, continuation: CheckedContinuation<Void, Error>)] = []

    init(capacity: Int = 3) {
        precondition(capacity > 0)
        self.capacity = capacity
    }

    var waitingCount: Int { waiters.count }

    func withPermit<T: Sendable>(_ transfer: @Sendable () async throws -> T) async throws -> T {
        let id = UUID()
        try await withTaskCancellationHandler {
            try Task.checkCancellation()
            if inUse < capacity {
                inUse += 1
            } else {
                try await withCheckedThrowingContinuation { continuation in
                    waiters.append((id, continuation))
                }
            }
        } onCancel: {
            Task { await self.cancel(id) }
        }
        defer { release() }
        try Task.checkCancellation()
        return try await transfer()
    }

    private func cancel(_ id: UUID) {
        guard let index = waiters.firstIndex(where: { $0.id == id }) else { return }
        waiters.remove(at: index).continuation.resume(throwing: CancellationError())
    }

    private func release() {
        if waiters.isEmpty {
            inUse -= 1
        } else {
            waiters.removeFirst().continuation.resume()
        }
    }
}

/// Cancellation removes only the calling subscriber, synchronously.
/// The final subscriber owns cancellation of the shared worker. The same
/// mutex orders last-subscriber cancellation and the atomic rename.
final class WeatherImageryFlight<Result: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var subscribers: [UUID: AsyncStream<Result>.Continuation] = [:]
    private var closed = false

    var callerCount: Int { lock.withLock { subscribers.count } }
    var callerIDs: Set<UUID> { lock.withLock { Set(subscribers.keys) } }

    static func start(with id: UUID) -> (WeatherImageryFlight, AsyncStream<Result>) {
        let flight = WeatherImageryFlight()
        return (flight, flight.makeSubscription(id))
    }

    func subscribe(_ id: UUID) -> AsyncStream<Result>? {
        lock.withLock {
            closed ? nil : makeSubscription(id)
        }
    }

    private func makeSubscription(_ id: UUID) -> AsyncStream<Result> {
        let pair = AsyncStream<Result>.makeStream(bufferingPolicy: .bufferingNewest(1))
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

    func finish(_ result: Result) {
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
        try publishForSubscribers { _ in try body() }
    }

    func publishForSubscribers(_ body: (Set<UUID>) throws -> Void) throws {
        try lock.withLock {
            guard !subscribers.isEmpty else { throw CancellationError() }
            try body(Set(subscribers.keys))
        }
    }
}


enum RefreshError: Error {
    case deadline, requestTimedOut, budget, obsolete, retryDeferred
}

struct WeatherImageryProjection {
    let effective: Date
    let device: Date

    func date(_ deadline: Date) -> Date {
        device.addingTimeInterval(deadline.timeIntervalSince(effective))
    }

    func reload(_ deadline: Date?, interval: TimeInterval) -> Date {
        guard let deadline, deadline > effective else { return device.addingTimeInterval(interval) }
        return date(deadline)
    }
}

struct WeatherImageryTime: Sendable {
    static let systemBoot = WidgetSystemMonotonicTimeSource().bootSessionIdentifier()
    // A live process cannot straddle a reboot. Never infer continuity from
    // two missing UUIDs, a boot date calculated from wall time, or uptime alone.
    static let process = UUID()

    let effective: Date
    let device: Date
    let instant: TimeInterval
    let boot: UUID?
    let trusted: Bool
    var continuity: UUID { boot ?? Self.process }
}

private extension Date {
    var validImageryDate: Bool {
        (0..<253_402_300_800).contains(timeIntervalSince1970)
    }
}

struct WeatherImageryRetry {
    // At most one entry per admitted request. Validate against the same
    // completion sample before comparing concurrent responses. Otherwise an
    // unrepresentable duration can displace a shorter valid instruction.
    var relative: [(instant: TimeInterval, serverDate: Date?)] = []
    var absolute: Date?
}

struct WeatherImageryAttemptState: Codable {
    var nextAttemptAt = Date.distantPast
    var failures = 0
    var missing: [Int64: Date] = [:]
    var recordedAt: Date?
    var recordedInstant: TimeInterval?
    var serverRetryAt: Date?

    // Optional additions to refresh.json. Keep the local reservation separate
    // from both kinds of server instruction and retain trusted dates through
    // a temporary loss of calibration.
    var continuity: UUID?
    var recordedTrusted: Bool?
    var relativeRetryAt: Date?
    var trustedRelativeDeadline: Date?
    var absoluteFallbackAt: Date?
    var recoveryUntil: Date?
    // A shorter concurrent hold may be the only one with a server Date.
    // Its wall deadline matters only if elapsed continuity is lost.
    var concurrentDeadline: Date?
    // A probe after bounded recovery cannot establish that a hold expired.
    // Keep the date dormant until calibration returns, even across probes.
    var deferredDeadline: Date?

    var eligibleAt: Date {
        max(nextAttemptAt, relativeRetryAt ?? .distantPast, absoluteFallbackAt ?? .distantPast)
    }

    private mutating func anchor(_ time: WeatherImageryTime) {
        recordedAt = time.effective
        recordedInstant = time.instant
        continuity = time.continuity
        recordedTrusted = time.trusted
    }

    // Without either time reference the true elapsed interval is unknowable.
    // Give an ambiguous server hold one recovery window (at most the longest
    // local backoff). Anchor it under the writer lock. Another process without
    // a boot UUID may only spend the remainder of that same device-time window.
    // This is a retry budget, never evidence the server deadline has passed.
    private static let recoveryLimit: TimeInterval = 3_600

    func retryBasis(at time: WeatherImageryTime) -> String {
        if recoveryUntil != nil { return "bounded-recovery" }
        if serverRetryAt != nil && eligibleAt == absoluteFallbackAt {
            return time.trusted ? "absolute" : "device-estimate"
        }
        if relativeRetryAt == eligibleAt { return "server-duration" }
        return "local"
    }

    @discardableResult
    mutating func project(at time: WeatherImageryTime) -> Bool {
        let now = time.effective
        guard let recordedAt else {
            // Old unanchored reservations are local wall dates.
            nextAttemptAt = min(nextAttemptAt, now.addingTimeInterval(Self.recoveryLimit))
            if let serverRetryAt {
                absoluteFallbackAt = time.trusted ? serverRetryAt : now.addingTimeInterval(Self.recoveryLimit)
                if !time.trusted { recoveryUntil = time.device.addingTimeInterval(Self.recoveryLimit) }
            }
            anchor(time)
            return eligibleAt > now
        }
        let wall = now.timeIntervalSince(recordedAt)
        let sameBoot = continuity == time.continuity && recordedInstant.map { time.instant >= $0 } == true
        let elapsed: TimeInterval?
        if sameBoot, let recordedInstant {
            elapsed = time.instant - recordedInstant
        } else if recordedTrusted == true && time.trusted && wall >= 0 {
            elapsed = wall
        } else {
            elapsed = nil
        }

        // Older writers folded a relative Retry-After into nextAttemptAt.
        // Only a wait exceeding the local ceiling is unambiguously server-directed.
        let legacyLimit = TimeInterval(failures + 1) * 1_200
        if continuity == nil, nextAttemptAt.timeIntervalSince(recordedAt) > legacyLimit {
            relativeRetryAt = nextAttemptAt
            nextAttemptAt = recordedAt
        }
        func shifted(_ date: Date) -> Date {
            date.addingTimeInterval(wall - (elapsed ?? max(0, wall)))
        }
        nextAttemptAt = shifted(nextAttemptAt)
        missing = missing.mapValues(shifted)

        if !sameBoot, let concurrentDeadline {
            deferredDeadline = max(deferredDeadline ?? concurrentDeadline, concurrentDeadline)
            self.concurrentDeadline = nil
        }
        if time.trusted, let deferredDeadline {
            serverRetryAt = max(serverRetryAt ?? deferredDeadline, deferredDeadline)
            self.deferredDeadline = nil
        }
        let previousRecovery = recoveryUntil
        func recovered(_ deadline: Date) -> Date {
            let duration = min(Self.recoveryLimit, max(0, deadline.timeIntervalSince(recordedAt)))
            let remaining = previousRecovery.map { max(0, $0.timeIntervalSince(time.device)) } ?? duration
            return now.addingTimeInterval(min(duration, remaining))
        }
        var recovering = false
        if let relative = relativeRetryAt {
            if time.trusted, let trustedRelativeDeadline, !sameBoot || previousRecovery != nil {
                // Restore once. Subsequent same-boot corrections must not move
                // the remaining duration of a relative instruction.
                relativeRetryAt = trustedRelativeDeadline
            } else if elapsed != nil {
                relativeRetryAt = shifted(relative)
                recovering = previousRecovery != nil
            } else {
                relativeRetryAt = recovered(relative)
                recovering = true
            }
            if time.trusted, !recovering, let projected = relativeRetryAt {
                // A cached response's Date can predate receipt. Never let it
                // shorten a duration established by a calibrated sample.
                trustedRelativeDeadline = max(trustedRelativeDeadline ?? projected, projected)
            }
        }
        if let serverRetryAt {
            if time.trusted {
                absoluteFallbackAt = serverRetryAt
            } else if let fallback = absoluteFallbackAt, sameBoot {
                absoluteFallbackAt = shifted(fallback)
                recovering = recovering || previousRecovery != nil
            } else {
                let estimate = absoluteFallbackAt ?? serverRetryAt
                absoluteFallbackAt = recovered(estimate)
                recovering = true
            }
        }
        if recovering {
            let end = max(relativeRetryAt ?? now, absoluteFallbackAt ?? now)
            let limit = time.device.addingTimeInterval(min(Self.recoveryLimit, end.timeIntervalSince(now)))
            recoveryUntil = min(previousRecovery ?? limit, limit)
        } else {
            recoveryUntil = nil
        }
        let reanchor = !sameBoot || recordedTrusted != time.trusted || (recoveryUntil == nil) != (previousRecovery == nil)
        anchor(time)
        return reanchor
    }

    mutating func reserve(at time: WeatherImageryTime, interval: TimeInterval) -> Bool {
        project(at: time)
        guard eligibleAt <= time.effective else { return false }
        missing = missing.filter { $0.value > time.effective }
        nextAttemptAt = time.effective.addingTimeInterval(interval)
        if !time.trusted {
            if let serverRetryAt {
                deferredDeadline = max(deferredDeadline ?? serverRetryAt, serverRetryAt)
            }
            if recoveryUntil != nil, let trustedRelativeDeadline {
                deferredDeadline = max(deferredDeadline ?? trustedRelativeDeadline, trustedRelativeDeadline)
            }
        }
        concurrentDeadline = nil
        serverRetryAt = nil
        relativeRetryAt = nil
        trustedRelativeDeadline = nil
        absoluteFallbackAt = nil
        recoveryUntil = nil
        return true
    }

    mutating func finish(
        at time: WeatherImageryTime, retry: WeatherImageryRetry,
        cancelled: Bool, transient: Bool, first: TimeInterval, repeated: TimeInterval
    ) -> Bool {
        let changed = project(at: time)
        let prior = failures
        if transient {
            failures = min(2, failures + 1)
            nextAttemptAt = max(nextAttemptAt, time.effective.addingTimeInterval(failures == 1 ? first : repeated))
        } else if !cancelled {
            failures = 0
        }
        for candidate in retry.relative where candidate.instant > time.instant {
            let deadline = time.effective.addingTimeInterval(candidate.instant - time.instant)
            guard deadline.validImageryDate else { continue }
            if let date = candidate.serverDate {
                concurrentDeadline = max(concurrentDeadline ?? date, date)
            }
            if let current = relativeRetryAt, current > deadline { continue }
            if relativeRetryAt == deadline && candidate.serverDate == nil { continue }
            relativeRetryAt = deadline
            trustedRelativeDeadline = time.trusted ? max(candidate.serverDate ?? deadline, deadline) : candidate.serverDate
        }
        if let concurrentDeadline, let trustedRelativeDeadline, concurrentDeadline <= trustedRelativeDeadline {
            self.concurrentDeadline = nil
        }
        if let date = retry.absolute, date.validImageryDate {
            // Calibration may have restored a prior hold during this probe.
            let absolute = max(serverRetryAt ?? date, date)
            serverRetryAt = absolute
            // Without server Date an uncalibrated device can already be ahead.
            // Preserve the original date for later calibration and count down a
            // bounded estimate monotonically until then.
            let estimate = absolute.timeIntervalSince(time.effective)
            let delay = estimate > 0 ? min(estimate, 86_400) : Self.recoveryLimit
            absoluteFallbackAt = time.trusted ? absolute : time.effective.addingTimeInterval(delay)
        }
        return changed || transient || prior != failures || relativeRetryAt != nil || serverRetryAt != nil
    }

    static func nextAttempt(load: () throws -> Data?, at time: WeatherImageryTime) -> Date? {
        guard var state = try? read(load()), state.nextAttemptAt != .distantPast else { return nil }
        state.project(at: time)
        return state.eligibleAt
    }

    static func read(_ data: Data?) -> Self {
        guard let data,
              var state = try? JSONDecoder().decode(Self.self, from: data),
              (0...2).contains(state.failures), state.missing.count <= 32,
              state.recordedInstant.map({ $0.isFinite && $0 >= 0 }) ?? true else { return Self() }
        guard state.nextAttemptAt.validImageryDate, state.recordedAt?.validImageryDate != false else { return Self() }
        if let anchor = state.recordedAt, state.continuity != nil {
            state.nextAttemptAt = min(state.nextAttemptAt, anchor.addingTimeInterval(recoveryLimit))
        }
        state.missing = state.missing.filter { _, date in
            date.validImageryDate && state.recordedAt.map { date.timeIntervalSince($0) <= recoveryLimit } != false
        }
        // A malformed optional field must not erase a valid local reservation.
        if state.relativeRetryAt?.validImageryDate == false { state.relativeRetryAt = nil }
        if state.trustedRelativeDeadline?.validImageryDate == false { state.trustedRelativeDeadline = nil }
        if state.serverRetryAt?.validImageryDate == false { state.serverRetryAt = nil }
        if state.absoluteFallbackAt?.validImageryDate == false || state.serverRetryAt == nil {
            state.absoluteFallbackAt = nil
        }
        if state.deferredDeadline?.validImageryDate == false { state.deferredDeadline = nil }
        if state.concurrentDeadline?.validImageryDate == false { state.concurrentDeadline = nil }
        if state.recoveryUntil?.validImageryDate == false { state.recoveryUntil = nil }
        return state
    }

    mutating func encoded() throws -> Data {
        if missing.count > 32 {
            missing = Dictionary(uniqueKeysWithValues: missing.sorted { $0.value > $1.value }.prefix(32).map {
                ($0.key, $0.value)
            })
        }
        return try JSONEncoder().encode(self)
    }
}

protocol WeatherImageryServerHold: Sendable {
    func deadline(at time: WeatherImageryTime, receiving retry: WeatherImageryRetry?) throws -> Date?
}

/// A single ledger spans the list, both candidate grids, and the one retry.
final class WeatherImageryNetwork: @unchecked Sendable {
    private let serverHold: (any WeatherImageryServerHold)?
    private let permits: WeatherImageryNetworkPermits
    private let clock: SatelliteRefreshClock
    private let policy: any WeatherImageryNetworkPolicy
    private let deadline: TimeInterval
    private let lock = NSLock()
    private var requests = 0
    private var bytes = 0
    private var successfulTiles = 0
    private var retries = 0
    private var retryUntil = WeatherImageryRetry()

    init(
        clock: SatelliteRefreshClock, policy: any WeatherImageryNetworkPolicy,
        deadline: TimeInterval, permits: WeatherImageryNetworkPermits = .shared,
        serverHold: (any WeatherImageryServerHold)? = nil
    ) {
        self.serverHold = serverHold
        self.permits = permits
        self.clock = clock
        self.policy = policy
        self.deadline = deadline
    }

    var counts: (requests: Int, tiles: Int, bytes: Int, retries: Int) {
        lock.withLock { (requests, successfulTiles, bytes, retries) }
    }

    var retryAfter: WeatherImageryRetry { lock.withLock { retryUntil } }

    private var hasRetryAfter: Bool { !retryUntil.relative.isEmpty || retryUntil.absolute != nil }

    var canAttemptFallback: Bool {
        guard !Task.isCancelled, clock.instant() + policy.requestDuration <= deadline else { return false }
        return lock.withLock {
            policy.maximumRequests - requests >= WeatherImageryGrid.coordinates.count
                && bytes < policy.totalBytes && !hasRetryAfter
        }
    }

    func checkDeadline() throws {
        try Task.checkCancellation()
        guard clock.instant() < deadline else { throw RefreshError.deadline }
    }

    func tiles<Tile: Sendable>(
        grid: [WeatherImageryTileCoordinate] = WeatherImageryGrid.coordinates,
        fetch: @escaping @Sendable (WeatherImageryTileCoordinate) async throws -> Tile
    ) async throws -> [Tile] {
        try checkDeadline()
        return try await withThrowingTaskGroup(of: Tile.self) { group in
            defer { group.cancelAll() }
            var remaining = grid.makeIterator()
            func enqueue(_ coordinate: SatelliteTileCoordinate) {
                group.addTask {
                    let tile = try await fetch(coordinate)
                    self.lock.withLock { self.successfulTiles += 1 }
                    return tile
                }
            }

            for coordinate in grid.prefix(max(1, policy.tileConcurrency)) {
                enqueue(coordinate)
                _ = remaining.next()
            }
            var tiles: [Tile] = []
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

    func data<Body: Sendable>(
        for request: URLRequest,
        maximumBytes: Int,
        isList: Bool,
        bodySize: @escaping @Sendable (Body) -> Int,
        fetch: @escaping @Sendable (URLRequest, Int, (@Sendable (Int) throws -> Void)?) async throws -> Body
    ) async throws -> Body {
        let limit = min(maximumBytes, isList ? policy.listBytes : policy.tileBytes)
        try checkDeadline()
        do {
            return try await transfer(request, limit: limit, retry: false, bodySize: bodySize, fetch: fetch)
        } catch {
            try checkDeadline()
            guard Self.httpStatus(error) != 429, Self.isTransient(error) else { throw error }
            return try await transfer(request, limit: limit, retry: true, previousError: error, bodySize: bodySize, fetch: fetch)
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

    private func transfer<Body: Sendable>(
        _ request: URLRequest, limit: Int, retry: Bool, previousError: Error? = nil,
        bodySize: @escaping @Sendable (Body) -> Int,
        fetch: @escaping @Sendable (URLRequest, Int, (@Sendable (Int) throws -> Void)?) async throws -> Body
    ) async throws -> Body {
        // Queue time is part of the network budget. Start the per-request
        // timer only after admission so another product cannot consume it.
        try await withThrowingTaskGroup(of: Body.self) { group in
            defer { group.cancelAll() }
            group.addTask {
                try await self.permits.withPermit {
                    try self.checkDeadline()
                    if let hold = self.serverHold, try hold.deadline(at: await self.clock.timelineTime(), receiving: nil) != nil {
                        throw RefreshError.retryDeferred
                    }
                    try self.checkDeadline()
                    guard try self.reserveRequest(retry: retry) else {
                        throw previousError ?? RefreshError.budget
                    }
                    let requestDeadline = min(self.deadline, self.clock.instant() + self.policy.requestDuration)
                    var boundedRequest = request
                    boundedRequest.timeoutInterval = max(0, requestDeadline - self.clock.instant())
                    let timedRequest = boundedRequest
                    return try await withThrowingTaskGroup(of: Body.self) { transfer in
                        defer { transfer.cancelAll() }
                        transfer.addTask {
                            do {
                                try self.checkDeadline()
                                guard self.clock.instant() < requestDeadline else { throw RefreshError.requestTimedOut }
                                let data = try await fetch(timedRequest, limit) { try self.account($0) }
                                try Task.checkCancellation()
                                guard self.clock.instant() < requestDeadline else { throw RefreshError.requestTimedOut }
                                guard bodySize(data) <= limit else { throw WeatherImageryTileError.responseTooLarge }
                                return data
                            } catch {
                                if case WeatherImageryTileError.httpRetryAfter(_, let value, let responseDate) = error {
                                    self.recordRetryAfter(value, responseDate: responseDate)
                                    if let hold = self.serverHold {
                                        _ = try hold.deadline(at: await self.clock.timelineTime(), receiving: self.retryAfter)
                                    }
                                }
                                throw error
                            }
                        }
                        transfer.addTask {
                            try await self.clock.sleep(requestDeadline)
                            throw RefreshError.requestTimedOut
                        }
                        guard let result = try await transfer.next() else { throw CancellationError() }
                        return result
                    }
                }
            }
            group.addTask {
                try await self.clock.sleep(self.deadline)
                throw RefreshError.deadline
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
        switch error as? WeatherImageryTileError {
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

    private func recordRetryAfter(_ value: String, responseDate: String?) {
        // Charge parsing and subsequent clock reads against the server delay.
        let received = clock.instant()
        let field = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let serverDate = responseDate.flatMap(Self.httpDate)
        if !field.isEmpty, field.utf8.allSatisfy({ (48...57).contains($0) }), let seconds = UInt64(field) {
            let duration = TimeInterval(seconds)
            recordRetryDelay(duration, received: received, deadline: serverDate?.addingTimeInterval(duration))
            return
        }
        guard let date = Self.httpDate(field) else { return }
        if let responseDate = serverDate {
            // Both headers came from the server's clock. Keep the resulting
            // delay even if the device clock is wrong or is corrected later.
            recordRetryDelay(date.timeIntervalSince(responseDate), received: received, deadline: date)
        } else {
            lock.withLock { retryUntil.absolute = max(retryUntil.absolute ?? date, date) }
        }
    }

    private func recordRetryDelay(_ seconds: TimeInterval, received: TimeInterval, deadline: Date?) {
        // Reject intervals that cannot be represented as a calendar date.
        guard seconds > 0, seconds < 253_402_300_800 else { return }
        let date = deadline?.validImageryDate == true ? deadline : nil
        lock.withLock { retryUntil.relative.append((received + seconds, date)) }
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
            if let date = formatter.date(from: field), date.validImageryDate { return date }
        }
        return nil
    }
}
