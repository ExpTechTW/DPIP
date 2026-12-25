import Darwin
import Foundation

struct WeatherRefreshIdentity: Equatable, Sendable {
    let observationEpoch: UUID
    let targetEpoch: UUID?
    let forecastEpoch: UUID
    let locationRegion: String?
    let locationGeneration: Int64?

    func matchesTarget(_ other: Self, allowingLocationGeneration generation: Int64? = nil) -> Bool {
        observationEpoch == other.observationEpoch && targetEpoch == other.targetEpoch
            && (locationGeneration == other.locationGeneration
                || (generation != nil && generation == other.locationGeneration))
    }
}

/// The app and extension open the same permanent inode. Cache clearing never
/// deletes this lock. No code holding it performs network or asynchronous work.
struct WeatherPublicationFence: Sendable {
    let containerURL: URL

    var directory: URL {
        containerURL.appendingPathComponent("WidgetSnapshots", isDirectory: true)
    }

    private var stateURL: URL {
        directory.appendingPathComponent("weather-publication.json")
    }

    struct State: Codable {
        var schemaVersion = 1
        var observationEpoch = UUID()
        var forecastEpoch = UUID()
        // A tombstone also forbids the pre-per-target observation fallback.
        var invalidatedTargets: [String: UUID] = [:]
        var currentLocation: Location?
        // No coordinates. The app can close the radar publication window
        // and discard its one private record while the extension is asleep.
        var radarRequest: UUID?
        var radarOwner: UUID?
        // A same-owner refresh supersedes a download, not a widget tap.
        var navigationGrant: UUID? {
            radarRequest != nil && radarSlot != nil ? radarOwner : nil
        }
        var radarSlot: Int?
        var radarAuthorization: UUID?
        var radarInventoryQuery: UUID?
        var radarPrecision: Bool?
        var radarAllowed: Bool?
        var radarInventoryEpoch: UUID?
        var pending: Deletion?
    }

    func refreshIdentity(for address: CurrentWeatherSnapshotAddress) throws -> WeatherRefreshIdentity {
        try withState { $0.refreshIdentity(for: address) }
    }

    struct Location: Codable {
        let regionCode: String?
        let changedAtGeneration: Int64
        // A same-township fix fences older moves without invalidating a
        // forecast bound to this continuous stay. Absent on older sidecars.
        var latestFixGeneration: Int64?
        var matchingSince: Int64?
    }

    struct Deletion: Codable {
        var observations = false
        var forecasts = false
        var targets: [String] = []
        var catalog: CatalogUpdate?
    }

    struct CatalogUpdate: Codable {
        let data: Data?
    }

    var catalogURL: URL {
        directory.appendingPathComponent("location-catalog.json")
    }

    func withState<T>(_ action: (inout State) throws -> T) throws -> T {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let path = directory.appendingPathComponent("weather-publication.lock").path
        let descriptor = open(path, O_CREAT | O_CLOEXEC | O_RDWR, S_IRUSR | S_IWUSR)
        guard descriptor >= 0 else { throw lockError() }
        defer { close(descriptor) }

        // The other process can be suspended. Bound the wait and fail closed.
        let start = clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)
        while flock(descriptor, LOCK_EX | LOCK_NB) != 0 {
            let code = errno
            guard code == EWOULDBLOCK || code == EINTR,
                  clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW) - start < 250_000_000
            else { throw lockError(code) }
            Thread.sleep(forTimeInterval: 0.002)
        }
        var state: State
        do {
            let handle = try FileHandle(forReadingFrom: stateURL)
            defer { try? handle.close() }
            // Includes a catalog update journal (one bounded channel payload).
            let maximumStateBytes = 256 * 1024
            guard let bytes = try handle.read(upToCount: maximumStateBytes + 1),
                  bytes.count <= maximumStateBytes else {
                throw CurrentWeatherSnapshotStorageError.invalidOrderingState
            }
            state = try JSONDecoder().decode(State.self, from: bytes)
            guard state.schemaVersion == 1 else {
                throw CurrentWeatherSnapshotStorageError.invalidOrderingState
            }
        } catch let error as CocoaError
            where error.code == .fileNoSuchFile || error.code == .fileReadNoSuchFile
        {
            state = State()
            try persist(state)
        }

        // Replay after interruption between committing the fence and deleting
        // the payloads. Until then no client can read or publish weather data.
        if state.pending != nil { try finishDeletion(&state) }
        return try action(&state)
    }

    func invalidate(_ deletion: Deletion, state: inout State) throws {
        if deletion.observations { state.observationEpoch = UUID() }
        if deletion.forecasts { state.forecastEpoch = UUID() }
        if deletion.observations || deletion.targets.contains("current-location") {
            state.currentLocation = nil
            state.radarAuthorization = UUID()
            state.radarRequest = nil
        }
        for target in deletion.targets { state.invalidatedTargets[target] = UUID() }
        state.pending = deletion
        try persist(state)
        try finishDeletion(&state)
    }

    private func finishDeletion(_ state: inout State) throws {
        guard let deletion = state.pending else { return }
        if deletion.observations || deletion.targets.contains("current-location") {
            try discardPrivateRadar(&state)
        }
        if deletion.observations {
            try remove(directory.appendingPathComponent("current-weather.json"))
            try remove(observationDirectory)
            try remove(orderingDirectory)
        }
        if deletion.forecasts {
            try remove(directory.appendingPathComponent("weather-forecast.json"))
            try remove(ForecastSnapshotLocation.directoryURL(in: containerURL))
        }
        for target in deletion.targets {
            guard let address = CurrentWeatherSnapshotAddress(sourceIdentifier: target) else {
                throw CurrentWeatherSnapshotStorageError.invalidOrderingState
            }
            try remove(observationDirectory.appendingPathComponent(address.filename))
            try remove(orderingDirectory.appendingPathComponent(address.filename + ".json"))
            try removeForecast(for: address)
        }
        if let update = deletion.catalog {
            try replaceCatalog(update.data)
        }
        state.pending = nil
        try persist(state)
    }

    func replaceCatalog(_ data: Data?) throws {
        if let data {
            try data.write(to: catalogURL, options: .atomic)
        } else {
            try remove(catalogURL)
        }
    }

    var observationDirectory: URL {
        directory.appendingPathComponent("current-weather", isDirectory: true)
    }

    var orderingDirectory: URL {
        directory.appendingPathComponent("current-weather-ordering", isDirectory: true)
    }

    func removeForecast(for address: CurrentWeatherSnapshotAddress) throws {
        try remove(ForecastSnapshotLocation.directoryURL(in: containerURL)
            .appendingPathComponent(address.filename))
    }

    @discardableResult
    func recordCurrentLocation(
        _ regionCode: String?, generation: Int64, state: inout State, matchingSince: Int64? = nil
    ) throws -> Bool {
        if let current = state.currentLocation,
           generation < (current.latestFixGeneration ?? current.changedAtGeneration) { return false }
        if regionCode == nil && state.radarSlot != nil {
            state.radarAuthorization = UUID()
            state.radarRequest = nil
            try persist(state)
            try discardPrivateRadar(&state)
        }
        let changed = state.currentLocation.flatMap { $0.regionCode == regionCode ? $0.changedAtGeneration : nil }
        let initial = state.currentLocation == nil ? matchingSince : nil
        state.currentLocation = Location(regionCode: regionCode, changedAtGeneration: changed ?? generation,
                                         latestFixGeneration: generation,
                                         matchingSince: changed == nil ? initial : state.currentLocation?.matchingSince)
        try persist(state)
        return true
    }

    /// The last widget may be removed without another extension callback.
    /// Never apply an empty app snapshot over a newer extension query.
    func retireRadarInventory(ifUnchanged ticket: UUID) throws {
        try withState { state in
            guard state.radarInventoryQuery == ticket else { return }
            state.radarInventoryQuery = nil
            state.radarInventoryEpoch = UUID()
            state.radarRequest = nil
            try persist(state)
            try discardPrivateRadar(&state)
            try persist(state)
        }
    }

    func retireRadarLocation(ifUnchanged ticket: UUID) throws {
        try withState { state in
            guard state.radarInventoryQuery == ticket, state.radarSlot != nil else { return }
            state.radarInventoryQuery = nil
            state.radarAuthorization = UUID()
            state.radarRequest = nil
            try persist(state)
            try discardPrivateRadar(&state)
            try persist(state)
        }
    }

    func discardPrivateRadar(_ state: inout State) throws {
        // All local staging, saved or current, now holds this same fence.
        // A pending record under this lock can only be crash residue.
        try remove(containerURL.appendingPathComponent("Library/Caches/LocalRadarWidget/v1/observation.pending"))
        if let slot = state.radarSlot, (0..<8).contains(slot) {
            let base = containerURL.appendingPathComponent("Library/Caches/LocalRadarWidget/slot-\(slot)/v1")
            try remove(base.appendingPathComponent("observation-a.record"))
            try remove(base.appendingPathComponent("observation-b.record"))
        }
        state.radarOwner = nil
        state.radarSlot = nil
        state.radarRequest = nil
    }

    @discardableResult
    func updateRadarAuthorization(allowed: Bool, precise: Bool) throws -> Bool {
        try withState { state in
            let changed = (!allowed && state.radarSlot != nil)
                || state.radarAllowed.map { $0 != allowed } == true
                || state.radarPrecision.map { $0 != precise } == true
            if changed {
                state.radarAuthorization = UUID()
                state.radarRequest = nil
                try persist(state)
                try discardPrivateRadar(&state)
            }
            if changed || state.radarPrecision == nil || state.radarAllowed == nil {
                state.radarAllowed = allowed
                state.radarPrecision = precise
                try persist(state)
            }
            return changed
        }
    }

    func persist(_ state: State) throws {
        try JSONEncoder().encode(state).write(to: stateURL, options: .atomic)
    }

    func remove(_ url: URL) throws {
        do {
            try FileManager.default.removeItem(at: url)
        } catch let error as CocoaError where error.code == .fileNoSuchFile {
            // Idempotent across a retry or process restart.
        }
    }

    private func lockError(_ code: Int32 = errno) -> POSIXError {
        POSIXError(POSIXErrorCode(rawValue: code) ?? .EIO)
    }
}

extension WeatherPublicationFence.State {
    func refreshIdentity(for address: CurrentWeatherSnapshotAddress) -> WeatherRefreshIdentity {
        let location = address == .currentLocation ? currentLocation : nil
        return WeatherRefreshIdentity(
            observationEpoch: observationEpoch,
            targetEpoch: invalidatedTargets[address.sourceIdentifier],
            forecastEpoch: forecastEpoch,
            locationRegion: location?.regionCode,
            locationGeneration: location?.changedAtGeneration
        )
    }
}
