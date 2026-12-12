import Foundation

/// Process-local admission. A cancelled transfer owns its slot until the
/// transport actually returns, including transports that ignore cancellation.
actor WeatherWidgetFlights<Key: Hashable & Sendable, Output: Sendable> {
    private typealias Waiter = AsyncStream<Output>.Continuation
    private struct Flight {
        let id: UUID
        let beforeDeadline: @Sendable () -> Bool
        let operation: @Sendable () async -> Output
        let timer: Task<Void, Never>
        let onTimeout: @Sendable () -> Void
        var waiters: [UUID: Waiter]
        var worker: Task<Void, Never>?
    }

    private let activeLimit: Int
    private let pendingLimit: Int
    private var flights: [Key: Flight] = [:]
    private var pending: [Key] = []
    private var active = 0

    init(activeLimit: Int, pendingLimit: Int) {
        precondition(activeLimit > 0 && pendingLimit >= 0)
        self.activeLimit = activeLimit
        self.pendingLimit = pendingLimit
    }

    func value(
        for key: Key,
        authorization: WidgetPublicationAuthorization,
        onTimeout: @escaping @Sendable () -> Void = {},
        operation: @escaping @Sendable () async -> Output
    ) async -> Output? {
        guard authorization.isEligible else { return nil }
        let (stream, waiter) = AsyncStream<Output>.makeStream(bufferingPolicy: .bufferingOldest(1))
        let subscriber = UUID()
        let id: UUID
        if let existing = flights[key] {
            guard existing.beforeDeadline(), !existing.waiters.isEmpty, existing.waiters.count < 32 else { return nil }
            id = existing.id
            flights[key]?.waiters[subscriber] = waiter
        } else {
            guard active < activeLimit || pending.count < pendingLimit else { return nil }
            // A full pool of cancelled, undrained workers has no known
            // progress. Preserve existing FIFO waiters and fail new work fast.
            guard active < activeLimit || flights.values.contains(where: {
                $0.worker != nil && !$0.waiters.isEmpty
            }) else { return nil }
            id = UUID()
            // The first caller supplies the maximum lifetime; later callers
            // have their own earlier or later publication deadlines.
            let timer = Task {
                do {
                    try await WidgetPublicationAuthorization.waitForDeadline(authorization.remainingNanoseconds)
                } catch { return }
                stop(key, id: id)
            }
            flights[key] = Flight(id: id, beforeDeadline: { authorization.remainingNanoseconds > 0 },
                                  operation: operation, timer: timer, onTimeout: onTimeout, waiters: [subscriber: waiter])
            pending.append(key)
            startPending()
        }

        var iterator = stream.makeAsyncIterator()
        let result = await iterator.next()
        if flights[key]?.id == id {
            flights[key]?.waiters.removeValue(forKey: subscriber)
            if flights[key]?.waiters.isEmpty == true { stop(key, id: id) }
        }
        return authorization.isEligible ? result : nil
    }

    private func startPending() {
        while active < activeLimit, !pending.isEmpty {
            let key = pending.removeFirst()
            guard let flight = flights[key] else { continue }
            guard flight.beforeDeadline() else {
                stop(key, id: flight.id)
                continue
            }
            active += 1
            let id = flight.id
            let beforeDeadline = flight.beforeDeadline
            let operation = flight.operation
            flights[key]?.worker = Task {
                guard !Task.isCancelled, beforeDeadline() else {
                    finish(key, id: id, result: nil)
                    return
                }
                let result = await operation()
                finish(key, id: id, result: result)
            }
        }
    }

    private func stop(_ key: Key, id: UUID) {
        guard let flight = flights[key], flight.id == id else { return }
        for waiter in flight.waiters.values { waiter.finish() }
        flights[key]?.waiters.removeAll()
        flight.timer.cancel()
        if let worker = flight.worker {
            if !worker.isCancelled && !flight.beforeDeadline() { flight.onTimeout() }
            worker.cancel()
        } else {
            pending.removeAll { $0 == key }
            flights.removeValue(forKey: key)
        }
    }

    private func finish(_ key: Key, id: UUID, result: Output?) {
        guard let flight = flights[key], flight.id == id else { return }
        flights.removeValue(forKey: key)
        flight.timer.cancel()
        active -= 1
        let expired = !flight.beforeDeadline()
        if expired && !flight.waiters.isEmpty { flight.onTimeout() }
        for waiter in flight.waiters.values {
            if !expired, let result { waiter.yield(result) }
            waiter.finish()
        }
        startPending()
    }

    var counts: (active: Int, pending: Int, waiters: Int) {
        (active, pending.count, flights.values.reduce(0) { $0 + $1.waiters.count })
    }
}
