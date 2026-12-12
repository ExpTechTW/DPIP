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
        try lock.withLock {
            guard !subscribers.isEmpty else { throw CancellationError() }
            try body()
        }
    }
}


enum RefreshError: Error {
    case deadline, requestTimedOut, budget, obsolete, retryDeferred
}

struct WeatherImageryAttemptState: Codable {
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

    static func nextAttempt(load: () throws -> Data?, at now: Date,
                            instant: TimeInterval, tolerance: TimeInterval) -> Date? {
        guard var state = try? read(load()), state.eligibleAt != .distantPast else { return nil }
        state.projectRelativeDates(at: now, instant: instant, tolerance: tolerance)
        return state.eligibleAt
    }

    static func read(_ data: Data?) -> Self {
        guard let data,
              let state = try? JSONDecoder().decode(Self.self, from: data),
              (0...2).contains(state.failures), state.missing.count <= 32 else { return Self() }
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

/// A single ledger spans the list, both candidate grids, and the one retry.
final class WeatherImageryNetwork: @unchecked Sendable {
    private let permits: WeatherImageryNetworkPermits
    private let clock: SatelliteRefreshClock
    private let policy: any WeatherImageryNetworkPolicy
    private let deadline: TimeInterval
    private let lock = NSLock()
    private var requests = 0
    private var bytes = 0
    private var successfulTiles = 0
    private var retries = 0
    private var retryUntil: (relative: TimeInterval?, absolute: Date?) = (nil, nil)

    init(
        clock: SatelliteRefreshClock, policy: any WeatherImageryNetworkPolicy,
        deadline: TimeInterval, permits: WeatherImageryNetworkPermits = .shared
    ) {
        self.permits = permits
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
            policy.maximumRequests - requests >= WeatherImageryGrid.coordinates.count
                && bytes < policy.totalBytes && !hasRetryAfter
        }
    }

    func checkDeadline() throws {
        try Task.checkCancellation()
        guard clock.instant() < deadline else { throw RefreshError.deadline }
    }

    func tiles<Tile: Sendable>(
        fetch: @escaping @Sendable (WeatherImageryTileCoordinate) async throws -> Tile
    ) async throws -> [Tile] {
        let grid = WeatherImageryGrid.coordinates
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
                                    await self.recordRetryAfter(value, responseDate: responseDate)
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
