import Darwin
import Foundation

protocol WidgetMonotonicTimeSource: Sendable {
    func elapsedMilliseconds() -> Int64
    func bootSessionIdentifier() -> UUID?
}

extension WidgetMonotonicTimeSource {
    func bootSessionIdentifier() -> UUID? { nil }
}

struct WidgetSystemMonotonicTimeSource: WidgetMonotonicTimeSource {
    func elapsedMilliseconds() -> Int64 {
        Int64(clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW) / 1_000_000)
    }

    func bootSessionIdentifier() -> UUID? {
        // This sysctl may be unavailable in the extension sandbox. A wall
        // clock boot date cannot substitute for an actual boot identifier.
        var bytes = [CChar](repeating: 0, count: 37)
        var size = bytes.count
        guard sysctlbyname("kern.bootsessionuuid", &bytes, &size, nil, 0) == 0,
              size == bytes.count, bytes.last == 0 else { return nil }
        return bytes.withUnsafeBufferPointer {
            UUID(uuidString: String(cString: $0.baseAddress!))
        }
    }
}

protocol WidgetServerClockTimeoutRunning: Sendable {
    func serverTimeUnixMilliseconds(
        from source: any WidgetServerTimeSource,
        timeout: TimeInterval
    ) async throws -> Int64
}

enum WidgetServerClockError: Error, Equatable {
    case timedOut
}

/// Tries each `WidgetServerTimeSource` in order and returns the first success.
///
/// Order is precision, not preference: `WidgetSNTPClient` first because its
/// RFC 5905 exchange resolves "now" to about a millisecond, then
/// `WidgetHTTPTimeSource` for the networks that block UDP/123, where one HTTPS
/// round trip gets within hundreds of milliseconds. A later source is consulted
/// only when every earlier one failed, so the accurate path is never traded away
/// for the reachable one.
///
/// Cancellation is not a failure to fall through from — `getTimeline` being torn
/// down should stop the chain, not send it on to the next host — so it
/// propagates instead of advancing, exactly as `WidgetSNTPClient` does across
/// its own hosts.
struct WidgetFallbackServerTimeSource: WidgetServerTimeSource {
    private let sources: [any WidgetServerTimeSource]

    init(_ sources: [any WidgetServerTimeSource]) {
        self.sources = sources
    }

    func serverTimeUnixMilliseconds() async throws -> Int64 {
        var lastError: Error = WidgetSNTPError.allHostsFailed
        for source in sources {
            do {
                return try await source.serverTimeUnixMilliseconds()
            } catch is CancellationError {
                throw CancellationError()
            } catch WidgetSNTPError.cancelled {
                throw CancellationError()
            } catch {
                lastError = error
            }
        }
        throw lastError
    }
}

struct WidgetTaskServerClockTimeout: WidgetServerClockTimeoutRunning {
    func serverTimeUnixMilliseconds(
        from source: any WidgetServerTimeSource,
        timeout: TimeInterval
    ) async throws -> Int64 {
        try await withThrowingTaskGroup(
            of: Int64.self,
            returning: Int64.self
        ) { group in
            group.addTask {
                try await source.serverTimeUnixMilliseconds()
            }
            group.addTask {
                let nanoseconds = UInt64(timeout * 1_000_000_000)
                try await Task.sleep(nanoseconds: nanoseconds)
                throw WidgetServerClockError.timedOut
            }

            defer {
                group.cancelAll()
            }
            guard let result = try await group.next() else {
                throw WidgetServerClockError.timedOut
            }
            return result
        }
    }
}

struct WidgetClockSample: Sendable {
    enum Source: Equatable, Sendable {
        case synchronized
        case persisted
        case device
    }

    let effectiveUnixMilliseconds: Int64
    let deviceUnixMilliseconds: Int64
    let source: Source

    var effective: Date {
        Date(timeIntervalSince1970: Double(effectiveUnixMilliseconds) / 1_000)
    }

    var device: Date {
        Date(timeIntervalSince1970: Double(deviceUnixMilliseconds) / 1_000)
    }
}

struct WidgetClockAnchor: Codable, Equatable, Sendable {
    let schemaVersion = 2
    let serverUnixMilliseconds: Int64
    let monotonicMilliseconds: Int64
    let requestStartedMilliseconds: Int64
    let bootSessionIdentifier: UUID?

    private enum CodingKeys: String, CodingKey {
        case schemaVersion, serverUnixMilliseconds, monotonicMilliseconds
        case requestStartedMilliseconds, bootSessionIdentifier
    }

    init(serverUnixMilliseconds: Int64, monotonicMilliseconds: Int64,
         requestStartedMilliseconds: Int64, bootSessionIdentifier: UUID?) {
        self.serverUnixMilliseconds = serverUnixMilliseconds
        self.monotonicMilliseconds = monotonicMilliseconds
        self.requestStartedMilliseconds = requestStartedMilliseconds
        self.bootSessionIdentifier = bootSessionIdentifier
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        guard try values.decode(Int.self, forKey: .schemaVersion) == 2 else {
            throw DecodingError.dataCorruptedError(
                forKey: .schemaVersion, in: values, debugDescription: "Unsupported clock anchor"
            )
        }
        serverUnixMilliseconds = try values.decode(Int64.self, forKey: .serverUnixMilliseconds)
        monotonicMilliseconds = try values.decode(Int64.self, forKey: .monotonicMilliseconds)
        requestStartedMilliseconds = try values.decode(Int64.self, forKey: .requestStartedMilliseconds)
        bootSessionIdentifier = try values.decodeIfPresent(UUID.self, forKey: .bootSessionIdentifier)
    }

    func isValid(at now: Int64) -> Bool {
        guard requestStartedMilliseconds >= 0,
              monotonicMilliseconds >= requestStartedMilliseconds,
              now >= monotonicMilliseconds,
              (0..<253_402_300_800_000).contains(serverUnixMilliseconds)
        else { return false }
        return now - monotonicMilliseconds < 86_400_000
    }

    func isNewer(than other: Self) -> Bool {
        // At millisecond resolution equal starts are indistinguishable.
        // Preserve the first committed anchor for that instant.
        requestStartedMilliseconds > other.requestStartedMilliseconds
    }
}

struct WidgetFileClockAnchorStore: Sendable {
    let containerURL: URL

    private var url: URL {
        containerURL.appendingPathComponent("WidgetSnapshots", isDirectory: true)
            .appendingPathComponent("server-clock.json")
    }

    func load(boot: UUID, at now: Int64) -> WidgetClockAnchor? {
        load(from: url, boot: boot, at: now)
    }

    private func load(from file: URL, boot: UUID, at now: Int64) -> WidgetClockAnchor? {
        guard let handle = try? FileHandle(forReadingFrom: file) else { return nil }
        defer { try? handle.close() }
        guard let bytes = try? handle.read(upToCount: 1_025), bytes.count <= 1_024,
              let anchor = try? JSONDecoder().decode(WidgetClockAnchor.self, from: bytes),
              anchor.bootSessionIdentifier == boot, anchor.isValid(at: now)
        else { return nil }
        return anchor
    }

    func publish(_ anchor: WidgetClockAnchor, using clock: any WidgetMonotonicTimeSource) throws {
        guard let boot = anchor.bootSessionIdentifier else { return }
        let data = try JSONEncoder().encode(anchor)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        // Compare and atomic replace under a single cross-process claim.
        try CurrentWeatherSnapshotFileCoordinator().coordinate(writingItemAt: url) { file in
            let now = clock.elapsedMilliseconds()
            guard anchor.isValid(at: now) else { return }
            if let existing = load(from: file, boot: boot, at: now),
               !anchor.isNewer(than: existing) {
                return
            }
            try data.write(to: file, options: .atomic)
        }
    }
}

actor WidgetServerClock {
    static let shared = WidgetServerClock(
        anchorStore: DPIPWidgetProviderRuntime.appGroupContainerURL.map {
            WidgetFileClockAnchorStore(containerURL: $0)
        }
    )

    private let deviceClock: any WidgetWallTimeSource
    private let monotonicClock: any WidgetMonotonicTimeSource
    private let serverTimeSource: any WidgetServerTimeSource
    private let timeoutRunner: any WidgetServerClockTimeoutRunning
    private let synchronizationTimeout: TimeInterval

    private let anchorStore: WidgetFileClockAnchorStore?
    private let boot: UUID?
    private var anchor: WidgetClockAnchor?
    private var synchronizationTask: Task<Bool, Never>?

    init(
        deviceClock: any WidgetWallTimeSource = WidgetSystemWallTimeSource(),
        monotonicClock: any WidgetMonotonicTimeSource =
            WidgetSystemMonotonicTimeSource(),
        // HTTP `/ntp` sits behind SNTP, not beside it: it is an order of
        // magnitude less precise, and is only reached on networks that block
        // UDP/123, where the alternative is no calibration at all.
        serverTimeSource: any WidgetServerTimeSource =
            WidgetFallbackServerTimeSource([
                WidgetSNTPClient(),
                WidgetHTTPTimeSource(),
            ]),
        timeoutRunner: any WidgetServerClockTimeoutRunning =
            WidgetTaskServerClockTimeout(),
        // Covers the whole chain, not one request: SNTP's primary→backup
        // fallback is 2 hosts × 3s, and the HTTP stage behind it adds 2s more.
        // Ten leaves headroom over that 8s worst case, and is only ever spent
        // when UDP/123 is blocked outright — the case the HTTP stage exists
        // for. A first-host success still returns in under 3s, which is what
        // getTimeline sees in the common path.
        synchronizationTimeout: TimeInterval = 10,
        anchorStore: WidgetFileClockAnchorStore? = nil
    ) {
        self.deviceClock = deviceClock
        self.monotonicClock = monotonicClock
        self.serverTimeSource = serverTimeSource
        self.timeoutRunner = timeoutRunner
        self.synchronizationTimeout = synchronizationTimeout
        self.anchorStore = anchorStore
        boot = monotonicClock.bootSessionIdentifier()
    }

    var hasSynchronized: Bool {
        sample().source != .device
    }

    @discardableResult
    func synchronize(maximumWait: TimeInterval? = nil) async -> Bool {
        if let synchronizationTask {
            return await synchronizationTask.value
        }

        let task = Task { () -> Bool in
            defer { synchronizationTask = nil }
            let started = monotonicClock.elapsedMilliseconds()
            let wall = deviceClock.now()
            let timeout = min(synchronizationTimeout, maximumWait ?? synchronizationTimeout)
            guard timeout.isFinite, timeout > 0 else { return false }
            do {
                let serverTime = try await timeoutRunner
                    .serverTimeUnixMilliseconds(
                        from: serverTimeSource,
                        timeout: timeout
                    )
                let now = monotonicClock.elapsedMilliseconds()
                // A timer can resume behind a buffered response after sleep.
                // Do not timestamp that old response as a fresh calibration.
                let elapsed = (Double(now) - Double(started)) / 1_000
                guard elapsed >= 0, elapsed <= timeout,
                      abs(deviceClock.now().timeIntervalSince(wall) - elapsed) <= 2 else { return false }
                let candidate = WidgetClockAnchor(
                    serverUnixMilliseconds: serverTime,
                    monotonicMilliseconds: now,
                    requestStartedMilliseconds: started,
                    bootSessionIdentifier: boot
                )
                guard candidate.isValid(at: now) else { return false }
                try? anchorStore?.publish(candidate, using: monotonicClock)
                anchor = candidate
                return true
            } catch {
                return false
            }
        }
        synchronizationTask = task
        return await task.value
    }

    func calibratedNowUnixMilliseconds() -> Int64 {
        sample().effectiveUnixMilliseconds
    }

    func sample() -> WidgetClockSample {
        let device = deviceUnixMilliseconds()
        let now = monotonicClock.elapsedMilliseconds()
        let local = anchor.flatMap { $0.isValid(at: now) ? $0 : nil }
        if let boot, let persisted = anchorStore?.load(boot: boot, at: now),
           local.map({ persisted != $0 && !$0.isNewer(than: persisted) }) ?? true {
            return WidgetClockSample(
                effectiveUnixMilliseconds: persisted.serverUnixMilliseconds
                    + (now - persisted.monotonicMilliseconds),
                deviceUnixMilliseconds: device, source: .persisted
            )
        }
        if let local {
            return WidgetClockSample(
                effectiveUnixMilliseconds: local.serverUnixMilliseconds
                    + (now - local.monotonicMilliseconds),
                deviceUnixMilliseconds: device, source: .synchronized
            )
        }
        return WidgetClockSample(
            effectiveUnixMilliseconds: device, deviceUnixMilliseconds: device, source: .device
        )
    }

    func currentWeatherSnapshotTime() -> CurrentWeatherSnapshotTime {
        sample().snapshotTime
    }

    private func deviceUnixMilliseconds() -> Int64 {
        let value = (deviceClock.now().timeIntervalSince1970 * 1_000).rounded()
        // Invalid injected/system dates must not trap on integer conversion.
        guard (0..<253_402_300_800_000).contains(value) else {
            return Int64((Date.now.timeIntervalSince1970 * 1_000).rounded())
        }
        return Int64(value)
    }
}

extension WidgetClockSample {
    var snapshotTime: CurrentWeatherSnapshotTime {
        CurrentWeatherSnapshotTime(
            calibratedNowUnixMilliseconds: effectiveUnixMilliseconds,
            calibratedTimeOffsetMilliseconds: Int(effectiveUnixMilliseconds - deviceUnixMilliseconds)
        )
    }
}
