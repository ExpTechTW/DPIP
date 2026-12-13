import Darwin
import Foundation

/// One operation's permission to commit. Retained by work that can outlive
/// the caller. All publication takes the storage lock before this lock.
final class WidgetPublicationAuthorization: @unchecked Sendable {
    static let weatherRefreshBudget: UInt64 = 12_000_000_000

    private let lock = NSLock()
    private let now: @Sendable () -> UInt64
    private let deadline: UInt64
    private let parent: WidgetPublicationAuthorization?
    private var revoked = false

    init(
        budgetNanoseconds: UInt64,
        now: @escaping @Sendable () -> UInt64 = { clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW) }
    ) {
        self.now = now
        parent = nil
        let (deadline, overflow) = now().addingReportingOverflow(budgetNanoseconds)
        self.deadline = overflow ? UInt64.max : deadline
    }

    private init(parent: WidgetPublicationAuthorization) {
        self.parent = parent
        now = parent.now
        deadline = parent.deadline
    }

    /// A refresh can stop weather publication while its original lease still
    /// permits writing the revocation fence. Admission also checks the parent
    /// under lock so either lease can close the publication window.
    func child() -> WidgetPublicationAuthorization {
        Self(parent: self)
    }

    var remainingNanoseconds: UInt64 {
        let instant = now()
        return deadline > instant ? deadline - instant : 0
    }

    var isEligible: Bool {
        lock.withLock { !revoked && !Task.isCancelled && now() < deadline } && (parent?.isEligible ?? true)
    }

    func revoke() {
        lock.withLock { revoked = true }
    }

    /// Called after validating durable identity, immediately before the first
    /// publication mutation. Admission here linearizes against revocation.
    /// A synchronous transaction admitted here can finish while revoke waits.
    func publish<T>(_ action: () throws -> T) rethrows -> T? {
        func publishIfEligible() throws -> T? {
            try lock.withLock {
                guard !revoked, !Task.isCancelled, now() < deadline else { return nil }
                return try action()
            }
        }
        if let parent { return try parent.publish(publishIfEligible) ?? nil }
        return try publishIfEligible()
    }

    /// Keep timer coalescing from consuming a significant part of the
    /// extension budget. The publication check always uses the raw deadline.
    static func waitForDeadline(_ nanoseconds: UInt64) async throws {
        if #available(iOS 16, macOS 13, *) {
            let clock = ContinuousClock()
            try await clock.sleep(
                until: clock.now.advanced(by: .nanoseconds(Int64(clamping: nanoseconds))),
                tolerance: .zero
            )
        } else {
            // Older Task.sleep implementations may defer a long timer or
            // pause in sleep. Recompute the remainder after each short wait.
            let start = clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)
            var elapsed: UInt64 = 0
            while elapsed < nanoseconds {
                try await Task.sleep(nanoseconds: min(500_000_000, nanoseconds - elapsed))
                elapsed = clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW) - start
            }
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
