import CryptoKit
import Darwin
import Foundation

/// Weather transport admission in elapsed time. The file is separate from
/// publication and its lock is held only during bounded file operations.
final class WeatherWidgetRetryStore: @unchecked Sendable {
    // Saturate only values outside representable scheduling time.
    static let maximumDelay: Int64 = 253_402_300_799_000
    private static let maximumEntries = 1_024
    private static let maximumBytes = 256 * 1_024

    private struct Entry: Codable, Equatable {
        let deadline: Int64
        let delay: Int64
        // Optional v1 fields. The absolute instruction cannot be converted
        // from an untrusted wall clock. Preserve the independent local floor.
        var serverDeadline: Int64?
        var fallbackDeadline: Int64?

        var heldUntil: Int64 { max(deadline, fallbackDeadline ?? 0) }
    }

    private struct State: Codable {
        var version = 1
        var boot: UUID?
        var entries: [String: Entry] = [:]
    }

    private let clock: any WidgetMonotonicTimeSource
    private let boot: UUID?
    private let directory: URL
    private let usualDelay: Int64
    private let lock = NSLock()
    private var fallback = State()
    private var fallbackUntil: Int64?
    private let global = "*"

    init(containerURL: URL, retryInterval: TimeInterval, clock: any WidgetMonotonicTimeSource = WidgetSystemMonotonicTimeSource()) {
        directory = containerURL.appendingPathComponent("WidgetSnapshots", isDirectory: true)
        self.clock = clock
        boot = clock.bootSessionIdentifier()
        usualDelay = max(1_000, min(Self.maximumDelay, Int64(retryInterval * 1_000)))
    }

    /// Returns remaining milliseconds. A held server instruction always wins
    /// over a shorter local retry. Check again when leaving the permit queue.
    func remaining(for url: URL, sample: WidgetClockSample? = nil) -> Int64 {
        update(for: url, delay: nil, sample: sample)
    }

    @discardableResult
    func failed(_ url: URL, retryAfter: Int64? = nil) -> Int64 {
        update(for: url, delay: max(usualDelay, min(Self.maximumDelay, retryAfter ?? 0)))
    }

    func failed(_ url: URL, instruction: WeatherWidgetRetryAfter, sample: WidgetClockSample) -> Int64 {
        if case .date(let date, nil) = instruction, sample.source == .device {
            let ms = (date.timeIntervalSince1970 * 1_000).rounded(.up)
            guard ms.isFinite, ms > 0, ms <= Double(Self.maximumDelay) else { return failed(url) }
            return update(for: url, delay: usualDelay, serverDeadline: Int64(ms))
        }
        return failed(url, retryAfter: instruction.milliseconds(sample: sample))
    }

    // A Retry-After for one township does not prevent the user moving
    // elsewhere. Throttle location checks separately across provider launches.
    private var locationCheck: URL { directory.appendingPathComponent("current-location") }

    func canRecheckLocation() -> Bool { remaining(for: locationCheck) == 0 }

    func noteLocationCheck() {
        _ = update(for: locationCheck, delay: usualDelay)
    }

    private func update(for url: URL, delay: Int64?, sample: WidgetClockSample? = nil,
                        serverDeadline: Int64? = nil) -> Int64 {
        let key = SHA256.hash(data: Data(url.absoluteString.utf8)).map { String(format: "%02x", $0) }.joined()
        return lock.withLock {
            let now = clock.elapsedMilliseconds()
            let trusted = sample.flatMap { $0.source == .device ? nil : $0.effectiveUnixMilliseconds }
            var remaining = apply(delay, for: key, to: &fallback, now: now,
                                  trusted: trusted, serverDeadline: serverDeadline)
            do {
                let durable = try withFileLock {
                    var state = try load()
                    let originalBoot = state.boot
                    // Restart on a proven reboot or a rollback of elapsed
                    // time. Without a boot UUID, elapsed since an earlier
                    // boot is a lower bound on real time since the receipt.
                    // Restarting on every extension launch could starve it.
                    let rollback = state.entries.values.contains { $0.deadline - $0.delay > now }
                    let reboot = state.boot != nil && boot != nil && state.boot != boot
                    if reboot || rollback {
                        state = State(boot: boot, entries: state.entries.mapValues {
                            Entry(deadline: now + $0.delay, delay: $0.delay, serverDeadline: $0.serverDeadline,
                                  fallbackDeadline: $0.fallbackDeadline.map { _ in now + 86_400_000 })
                        })
                    }
                    if state.boot == nil { state.boot = boot }
                    let before = state.entries.count
                    let existing = state.entries[global]
                    let previous = state.entries[key]
                    let result = apply(delay, for: key, to: &state, now: now,
                                       trusted: trusted, serverDeadline: serverDeadline)
                    if delay != nil || originalBoot != state.boot || rollback || before != state.entries.count
                        || existing != state.entries[global] || previous != state.entries[key] {
                        try persist(state)
                    }
                    return result
                }
                remaining = max(remaining, durable)
                fallbackUntil = nil
            } catch {
                // Use one local cooldown per storage outage. Keep any explicit
                // retry instruction in memory if durable storage is unavailable.
                if fallbackUntil == nil { fallbackUntil = now + usualDelay }
                remaining = max(remaining, (fallbackUntil ?? now) - now)
            }
            return remaining
        }
    }

    private func apply(_ delay: Int64?, for key: String, to state: inout State, now: Int64,
                       trusted: Int64?, serverDeadline: Int64?) -> Int64 {
        // Only a trusted sample can turn an absolute date into elapsed time.
        // Resolve once so subsequent wall jumps cannot move the decision.
        if let trusted {
            for name in [key, global] {
                guard var entry = state.entries[name], let date = entry.serverDeadline else { continue }
                let remaining = max(0, date - trusted)
                if now + remaining > entry.deadline {
                    entry = Entry(deadline: now + remaining, delay: remaining)
                }
                entry.serverDeadline = nil
                entry.fallbackDeadline = nil
                state.entries[name] = entry
            }
        }
        state.entries = state.entries.filter { $0.value.heldUntil > now }
        if let delay {
            // Preserve space for a conservative global cooldown if the bounded
            // per-URL map fills. Never evict an active server instruction.
            let destination = state.entries[key] != nil || state.entries.count < Self.maximumEntries - 1
                ? key : global
            let previous = state.entries[destination]
            var entry = previous ?? Entry(deadline: now + delay, delay: delay)
            if entry.deadline < now + delay {
                entry = Entry(deadline: now + delay, delay: delay, serverDeadline: previous?.serverDeadline,
                              fallbackDeadline: previous?.fallbackDeadline)
            }
            if let serverDeadline {
                entry.serverDeadline = max(serverDeadline, entry.serverDeadline ?? 0)
                entry.fallbackDeadline = now + 86_400_000
            }
            state.entries[destination] = entry
        }
        return max(0, max(state.entries[key]?.heldUntil ?? 0, state.entries[global]?.heldUntil ?? 0) - now)
    }

    private var file: URL { directory.appendingPathComponent("weather-retry.json") }

    private func withFileLock<T>(_ action: () throws -> T) throws -> T {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let path = directory.appendingPathComponent("weather-retry.lock").path
        let fd = open(path, O_CREAT | O_CLOEXEC | O_RDWR, S_IRUSR | S_IWUSR)
        guard fd >= 0 else { throw POSIXError(.EIO) }
        defer { close(fd) }
        // Concurrent updates are short. Treat contention as a storage outage,
        // rather than ever waiting on an extension that might be suspended.
        let started = clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)
        while flock(fd, LOCK_EX | LOCK_NB) != 0 {
            guard errno == EWOULDBLOCK || errno == EINTR,
                  clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW) - started < 20_000_000 else {
                throw POSIXError(.EAGAIN)
            }
            Thread.sleep(forTimeInterval: 0.001)
        }
        return try action()
    }

    private func load() throws -> State {
        let handle: FileHandle
        do {
            handle = try FileHandle(forReadingFrom: file)
        } catch let error as CocoaError
            where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
            return State(boot: boot)
        }
        defer { try? handle.close() }
        if let data = try handle.read(upToCount: Self.maximumBytes + 1),
           data.count <= Self.maximumBytes,
           let state = try? JSONDecoder().decode(State.self, from: data),
           state.version == 1, state.entries.count <= Self.maximumEntries,
           state.entries.allSatisfy({ key, value in
               (key == global || (key.count == 64 && key.allSatisfy(\.isHexDigit)))
                   && (1...Self.maximumDelay).contains(value.delay)
                   && (value.delay...Int64.max / 2).contains(value.deadline)
                   && (value.serverDeadline == nil) == (value.fallbackDeadline == nil)
                   && (1...Self.maximumDelay).contains(value.serverDeadline ?? 1)
                   && (1...Int64.max / 2).contains(value.fallbackDeadline ?? 1)
           }) {
            return state
        }
        let replacement = State(boot: boot, entries: [
            global: Entry(deadline: clock.elapsedMilliseconds() + usualDelay, delay: usualDelay)
        ])
        try persist(replacement)
        return replacement
    }

    private func persist(_ state: State) throws {
        try JSONEncoder().encode(state).write(to: file, options: .atomic)
    }
}

/// Preserve a server date until the flight can interpret it using a time
/// sample. The HTTP Date, when present, avoids trusting a changed device clock.
enum WeatherWidgetRetryAfter: Error {
    case seconds(Int64)
    case date(Date, serverDate: Date?)

    init?(_ response: HTTPURLResponse) {
        guard let value = response.value(forHTTPHeaderField: "Retry-After")?
            .trimmingCharacters(in: .whitespaces),
              !value.isEmpty else { return nil }
        if value.utf8.allSatisfy({ (48...57).contains($0) }) {
            self = .seconds(Int64(value) ?? Int64.max)
            return
        }
        let parser = DateFormatter()
        parser.locale = Locale(identifier: "en_US_POSIX")
        parser.timeZone = TimeZone(secondsFromGMT: 0)
        parser.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        guard let date = parser.date(from: value) else { return nil }
        self = .date(date, serverDate: response.value(forHTTPHeaderField: "Date").flatMap(parser.date(from:)))
    }

    func milliseconds(sample: WidgetClockSample) -> Int64 {
        let cap = WeatherWidgetRetryStore.maximumDelay / 1_000
        switch self {
        case .seconds(let seconds):
            return min(cap, max(0, seconds)) * 1_000
        case .date(let date, let serverDate):
            guard let reference = serverDate ?? (sample.source == .device ? nil : sample.effective) else {
                return 86_400_000
            }
            let seconds = date.timeIntervalSince(reference)
            guard seconds.isFinite else { return 0 }
            return Int64((max(0, min(Double(cap), seconds)) * 1_000).rounded(.up))
        }
    }
}
