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

    private struct Entry: Codable {
        let deadline: Int64
        let delay: Int64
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
    func remaining(for url: URL) -> Int64 {
        update(for: url, delay: nil)
    }

    @discardableResult
    func failed(_ url: URL, retryAfter: Int64? = nil) -> Int64 {
        update(for: url, delay: max(usualDelay, min(Self.maximumDelay, retryAfter ?? 0)))
    }

    private func update(for url: URL, delay: Int64?) -> Int64 {
        let key = SHA256.hash(data: Data(url.absoluteString.utf8)).map { String(format: "%02x", $0) }.joined()
        return lock.withLock {
            let now = clock.elapsedMilliseconds()
            var remaining = apply(delay, for: key, to: &fallback, now: now)
            do {
                let durable = try withFileLock {
                    var state = try load()
                    let originalBoot = state.boot
                    // Restart on a proven reboot or a rollback of elapsed
                    // time. Without a boot UUID, elapsed since an earlier
                    // boot is a lower bound on real time since the receipt.
                    // Restarting on every extension launch could starve it.
                    let rollback = state.entries.values.contains { $0.deadline - $0.delay > now }
                    if state.boot != boot || rollback {
                        state = State(boot: boot, entries: state.entries.mapValues {
                            Entry(deadline: now + $0.delay, delay: $0.delay)
                        })
                    }
                    let before = state.entries.count
                    let existing = state.entries[global]
                    let result = apply(delay, for: key, to: &state, now: now)
                    if delay != nil || originalBoot != boot || rollback || before != state.entries.count
                        || existing?.deadline != state.entries[global]?.deadline {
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

    private func apply(_ delay: Int64?, for key: String, to state: inout State, now: Int64) -> Int64 {
        state.entries = state.entries.filter { $0.value.deadline > now }
        if let delay {
            // Preserve space for a conservative global cooldown if the bounded
            // per-URL map fills. Never evict an active server instruction.
            let destination = state.entries[key] != nil || state.entries.count < Self.maximumEntries - 1
                ? key : global
            if state.entries[destination]?.deadline ?? 0 < now + delay {
                state.entries[destination] = Entry(deadline: now + delay, delay: delay)
            }
        }
        return max(0, max(state.entries[key]?.deadline ?? 0, state.entries[global]?.deadline ?? 0) - now)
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
                // Absolute date without a server time reference. Defer a
                // full day or the apparent delay, whichever is longer.
                let delay = max(86_400, date.timeIntervalSince(sample.device))
                return Int64(min(Double(cap), delay) * 1_000)
            }
            return Int64(max(0, min(Double(cap), date.timeIntervalSince(reference))) * 1_000)
        }
    }
}
