import Foundation

/// Both list and tile requests are required to acquire a frame. Until
/// upstream publishes narrower scope, share server holds across the tnn1
/// radar pipeline only. A local failure never enters this ledger.
struct RadarServerHold: WeatherImageryServerHold {
    private let files: WeatherImageryObservationFiles
    private let recovery: WeatherImageryObservationFiles
    private let nationwide: WeatherImageryObservationFiles
    private let name = "hold.json"

    init(containerURL: URL) {
        files = .init(containerURL: containerURL, namespace: "RadarServer-tnn1")
        recovery = .init(containerURL: containerURL, namespace: "RadarServer-tnn1-recovery")
        nationwide = .init(containerURL: containerURL, namespace: "RadarWidget")
    }

    func deadline(at time: WeatherImageryTime, receiving retry: WeatherImageryRetry? = nil) throws -> Date? {
        let primary: Date?
        do {
            primary = try update(files, at: time, receiving: retry, migrate: true)
        } catch {
            // A suspended process may own the main lock at header handoff.
            // Persist independently, then require both ledgers on admission.
            guard let retry else { throw error }
            return try update(recovery, at: time, receiving: retry, migrate: false)
        }
        let secondary = try update(recovery, at: time, receiving: nil, migrate: false)
        return [primary, secondary].compactMap { $0 }.max()
    }

    private func update(_ files: WeatherImageryObservationFiles, at sample: WeatherImageryTime,
                        receiving retry: WeatherImageryRetry?, migrate: Bool) throws -> Date? {
        try files.transaction {
            let url = files.coordinationDirectory.appendingPathComponent(name)
            let data = try files.readRecord(at: url, maximumBytes: 4096)
            var state: WeatherImageryAttemptState
            if let data {
                state = .read(data)
                guard state.recordedAt != nil else { throw WeatherImageryObservationStoreError.invalidStorageItem }
            } else if try files.attributes(at: url) != nil {
                throw WeatherImageryObservationStoreError.invalidStorageItem
            } else if migrate {
                // Upgrade an existing nationwide reservation once. Exclude
                // its local interval and failure counter from shared scope.
                let legacy = nationwide.coordinationDirectory.appendingPathComponent("refresh.json")
                state = .read(try nationwide.readRecord(at: legacy, maximumBytes: 4096))
            } else {
                guard retry != nil else { return nil }
                state = .init()
            }
            // The clock was sampled before acquiring the lock. A late
            // arrival on this boot must not trigger bounded boot recovery.
            let time: WeatherImageryTime
            if state.continuity == sample.continuity, let instant = state.recordedInstant,
               instant > sample.instant, let date = state.recordedAt {
                time = .init(effective: date, device: sample.device.addingTimeInterval(instant - sample.instant),
                             instant: instant, boot: sample.boot, trusted: state.recordedTrusted == true)
            } else {
                time = sample
            }
            var changed = state.project(at: time)
            state.nextAttemptAt = time.effective
            state.failures = 0
            if state.eligibleAt <= time.effective {
                // Retain dormant absolute dates for later recalibration.
                if state.relativeRetryAt != nil || state.serverRetryAt != nil {
                    _ = state.reserve(at: time, interval: 0)
                    changed = true
                }
            }
            if let retry {
                // finish may replace a shorter relative hold carrying the
                // only trusted wall date with a longer, undated response.
                if let trusted = state.trustedRelativeDeadline {
                    state.concurrentDeadline = max(state.concurrentDeadline ?? trusted, trusted)
                }
                _ = state.finish(at: time, retry: retry, cancelled: false, transient: false, first: 0, repeated: 0)
                changed = true
            }
            if changed || data == nil {
                try files.replaceState(state.encoded(), named: name)
            }
            let remaining = state.eligibleAt.timeIntervalSince(time.effective)
            guard remaining > 0 else { return nil }
            return sample.effective.addingTimeInterval(remaining + (time.instant - sample.instant))
        }
    }
}
