import Darwin
import Foundation

/// One operation's permission to commit. Retained by work that can outlive
/// the caller. All publication takes the storage lock before this lock.
final class WidgetPublicationAuthorization: @unchecked Sendable {
    static let weatherRefreshBudget: UInt64 = 12_000_000_000

    private let lock = NSLock()
    private let now: @Sendable () -> UInt64
    private let deadline: UInt64
    private var revoked = false

    init(
        budgetNanoseconds: UInt64,
        now: @escaping @Sendable () -> UInt64 = { clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW) }
    ) {
        self.now = now
        let (deadline, overflow) = now().addingReportingOverflow(budgetNanoseconds)
        self.deadline = overflow ? UInt64.max : deadline
    }

    var isEligible: Bool {
        lock.withLock { !revoked && !Task.isCancelled && now() < deadline }
    }

    func revoke() {
        lock.withLock { revoked = true }
    }

    /// Called after validating durable identity, immediately before the first
    /// publication mutation. Admission here linearizes against revocation.
    /// A synchronous transaction admitted here can finish while revoke waits.
    func publish<T>(_ action: () throws -> T) rethrows -> T? {
        try lock.withLock {
            guard !revoked, !Task.isCancelled, now() < deadline else { return nil }
            return try action()
        }
    }

    /// Race only the caller's wait. Cancellation of the work is best effort.
    /// The publication lease, retained by the worker, is the actual fence.
    static func run<Result: Sendable>(
        budgetNanoseconds: UInt64,
        unavailable: Result,
        now: @escaping @Sendable () -> UInt64 = { clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW) },
        wait: @escaping @Sendable (UInt64) async throws -> Void = {
            try await Task.sleep(nanoseconds: $0)
        },
        operation: @escaping @Sendable (WidgetPublicationAuthorization) async -> Result
    ) async -> Result {
        let authorization = Self(budgetNanoseconds: budgetNanoseconds, now: now)
        let (results, continuation) = AsyncStream<Result>.makeStream(bufferingPolicy: .bufferingOldest(1))
        return await withTaskCancellationHandler {
            guard authorization.isEligible else { return unavailable }
            let worker = Task {
                guard authorization.isEligible else { return }
                let result = await operation(authorization)
                continuation.yield(result)
                continuation.finish()
            }
            let timer = Task {
                do {
                    let now = authorization.now()
                    try await wait(authorization.deadline > now ? authorization.deadline - now : 0)
                } catch { return }
                authorization.revoke()
                continuation.finish()
            }
            defer {
                authorization.revoke()
                worker.cancel()
                timer.cancel()
                continuation.finish()
            }
            var iterator = results.makeAsyncIterator()
            return await iterator.next() ?? unavailable
        } onCancel: {
            authorization.revoke()
            continuation.finish()
        }
    }
}
