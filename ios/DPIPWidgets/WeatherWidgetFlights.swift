import Foundation

/// A URL can serve both a saved location and the current fix. A caller
/// after a clear or recreation must not adopt its predecessor's response.
struct WeatherWidgetTransferIdentity: Sendable {
    let source: String
    let scope: UUID
    let observations: UUID
    let forecasts: UUID?
}

/// Process-local admission. A cancelled transfer owns its slot until the
/// transport actually returns, including transports that ignore cancellation.
actor WeatherWidgetFlights<Key: Hashable & Sendable, Output: Sendable> {
    private struct Waiter {
        let authorization: WidgetPublicationAuthorization
        let stream: AsyncStream<Output>.Continuation
        let allowed: @Sendable () async -> Bool
        let completed: @Sendable (Output, WidgetPublicationAuthorization) -> Void
    }
    typealias AdmissionCheck = @Sendable () -> Output?

    private struct Flight {
        let id: UUID
        let beforeDeadline: @Sendable () -> Bool
        let operation: @Sendable () async -> Output
        let prepareAdmission: @Sendable () async -> AdmissionCheck
        let timer: Task<Void, Never>
        let onTimeout: @Sendable () -> Void
        var waiters: [UUID: Waiter]
        var bindings: [String: WeatherWidgetTransferIdentity] = [:]
        let deadline: WidgetPublicationAuthorization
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
        binding: WeatherWidgetTransferIdentity? = nil,
        canStart: @escaping @Sendable () async -> Bool = { true },
        prepareAdmission: @escaping @Sendable () async -> AdmissionCheck = { { nil } },
        onResult: @escaping @Sendable (Output, WidgetPublicationAuthorization) -> Void = { _, _ in },
        onTimeout: @escaping @Sendable () -> Void = {},
        operation: @escaping @Sendable () async -> Output
    ) async -> Output? {
        guard authorization.isEligible else { return nil }
        let (stream, continuation) = AsyncStream<Output>.makeStream(bufferingPolicy: .bufferingOldest(1))
        let waiter = Waiter(authorization: authorization, stream: continuation, allowed: canStart, completed: onResult)
        let subscriber = UUID()
        let id: UUID
        if let existing = flights[key] {
            guard existing.beforeDeadline(), !existing.waiters.isEmpty, existing.waiters.count < 32 else { return nil }
            if let binding {
                if let first = existing.bindings.values.first {
                    guard first.observations == binding.observations, first.forecasts == binding.forecasts else { return nil }
                }
                if let previous = existing.bindings[binding.source], previous.scope != binding.scope { return nil }
                flights[key]?.bindings[binding.source] = binding
            }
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
                                  operation: operation, prepareAdmission: prepareAdmission,
                                  timer: timer, onTimeout: onTimeout, waiters: [subscriber: waiter],
                                  deadline: authorization)
            if let binding { flights[key]?.bindings[binding.source] = binding }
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

    private func admission(
        for key: Key, id: UUID, checkHold: AdmissionCheck
    ) async -> (allowed: Bool, held: Output?) {
        var checked = Set<UUID>()
        while let flight = flights[key], flight.id == id, !Task.isCancelled, flight.beforeDeadline(),
              let (subscriber, permission) = flight.waiters.first(where: { !checked.contains($0.key) }) {
            checked.insert(subscriber)
            guard await permission.allowed(), flights[key]?.id == id, flights[key]?.waiters[subscriber] != nil
            else { continue }
            let held = checkHold()
            if permission.authorization.isEligible { return (true, held) }
        }
        return (false, nil)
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
            let prepareAdmission = flight.prepareAdmission
            flights[key]?.worker = Task {
                // Gather any asynchronous inputs before checking subscribers.
                // Evaluate the transport hold just before dispatch.
                let checkHold = await prepareAdmission()
                let (allowed, held) = await admission(for: key, id: id, checkHold: checkHold)
                guard allowed, !Task.isCancelled, beforeDeadline() else {
                    finish(key, id: id, result: nil)
                    return
                }
                if let held {
                    finish(key, id: id, result: held)
                    return
                }
                let result = await operation()
                finish(key, id: id, result: result)
            }
        }
    }

    private func stop(_ key: Key, id: UUID) {
        guard let flight = flights[key], flight.id == id else { return }
        for waiter in flight.waiters.values { waiter.stream.finish() }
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
            if !expired, let result {
                waiter.completed(result, flight.deadline)
                waiter.stream.yield(result)
            }
            waiter.stream.finish()
        }
        startPending()
    }

    var counts: (active: Int, pending: Int, waiters: Int) {
        (active, pending.count, flights.values.reduce(0) { $0 + $1.waiters.count })
    }
}
