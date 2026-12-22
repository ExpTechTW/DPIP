import CryptoKit
import Foundation

enum CurrentWeatherSnapshotWriteResult: Equatable, Sendable {
    case written
    case rejected
}

struct CurrentWeatherSnapshotWriteToken: Equatable, Sendable {
    let address: CurrentWeatherSnapshotAddress
    let generation: Int64
    var observationEpoch: UUID? = nil
    var targetEpoch: UUID? = nil
}

struct ForecastObservationIdentity: Equatable, Sendable {
    let address: CurrentWeatherSnapshotAddress
    let observationEpoch: UUID
    let targetEpoch: UUID?
    let forecastEpoch: UUID
    let resolutionGeneration: Int64?
    let locationGeneration: Int64
    let snapshotSHA256: String
}

enum CurrentWeatherSnapshotStorageError: Error {
    case coordinationFailed
    case invalidOrderingState
    case invalidSnapshot
    case generationExhausted
    case invalidWriteToken
}

protocol CurrentWeatherSnapshotCoordinating: Sendable {
    func coordinate<T>(
        writingItemAt url: URL,
        _ accessor: (URL) throws -> T
    ) throws -> T

    /// Coordinates a deletion, which is not the same claim as a replacement.
    ///
    /// `.forDeleting` is what tells a presenter the item is going away rather
    /// than changing, and it is the option `removeAll` needs on a whole
    /// directory: a delete claim on a directory conflicts with a write claim
    /// on anything inside it, which is what makes clearing atomic against a
    /// `beginWrite` or `replace` already in flight for one of its snapshots.
    /// Declared here rather than defaulted in an extension on purpose — a
    /// default would let a test double inherit real coordination it never
    /// performs, and the resulting green test would say nothing.
    func coordinate<T>(
        deletingItemAt url: URL,
        _ accessor: (URL) throws -> T
    ) throws -> T
}

struct CurrentWeatherSnapshotFileCoordinator:
    CurrentWeatherSnapshotCoordinating
{
    func coordinate<T>(
        writingItemAt url: URL,
        _ accessor: (URL) throws -> T
    ) throws -> T {
        try coordinate(url, options: .forReplacing, accessor)
    }

    func coordinate<T>(
        deletingItemAt url: URL,
        _ accessor: (URL) throws -> T
    ) throws -> T {
        try coordinate(url, options: .forDeleting, accessor)
    }

    private func coordinate<T>(
        _ url: URL,
        options: NSFileCoordinator.WritingOptions,
        _ accessor: (URL) throws -> T
    ) throws -> T {
        let coordinator = NSFileCoordinator(filePresenter: nil)
        var coordinationError: NSError?
        var accessorResult: Result<T, Error>?

        coordinator.coordinate(
            writingItemAt: url,
            options: options,
            error: &coordinationError
        ) { coordinatedURL in
            accessorResult = Result {
                try accessor(coordinatedURL)
            }
        }

        if let accessorResult {
            return try accessorResult.get()
        }
        if let coordinationError {
            throw coordinationError
        }
        throw CurrentWeatherSnapshotStorageError.coordinationFailed
    }
}

protocol CurrentWeatherSnapshotPersisting: Sendable {
    func write(_ data: Data, to url: URL) throws
}

struct CurrentWeatherSnapshotAtomicPersister:
    CurrentWeatherSnapshotPersisting
{
    func write(_ data: Data, to url: URL) throws {
        try data.write(to: url, options: .atomic)
    }
}

struct CurrentWeatherSnapshotStorage: Sendable {
    let containerURL: URL
    private var fence: WeatherPublicationFence { .init(containerURL: containerURL) }
    private let coordinator: any CurrentWeatherSnapshotCoordinating
    private let persister: any CurrentWeatherSnapshotPersisting

    init(
        containerURL: URL,
        coordinator: any CurrentWeatherSnapshotCoordinating =
            CurrentWeatherSnapshotFileCoordinator(),
        persister: any CurrentWeatherSnapshotPersisting =
            CurrentWeatherSnapshotAtomicPersister()
    ) {
        self.containerURL = containerURL
        self.coordinator = coordinator
        self.persister = persister
    }

    func snapshotURL(
        for address: CurrentWeatherSnapshotAddress
    ) -> URL {
        snapshotDirectoryURL
            .appendingPathComponent(address.filename)
    }

    /// Reserves a per-target generation when a logical refresh begins.
    ///
    /// The persisted counter, rather than a wall or monotonic clock, gives
    /// Runner and Widget Extension processes one comparable ordering domain.
    func beginWrite(
        for address: CurrentWeatherSnapshotAddress,
        authorization: WidgetPublicationAuthorization? = nil,
        refreshIdentity: WeatherRefreshIdentity? = nil,
        validateTarget: (_ previouslyInvalidated: Bool) -> Bool = { _ in true }
    ) throws -> CurrentWeatherSnapshotWriteToken {
        try createDirectories()
        let destination = snapshotURL(for: address)

        return try coordinator.coordinate(
            writingItemAt: destination
        ) { coordinatedDestination in
            try fence.withState { identity in
                try createDirectories()
                guard refreshIdentity.map({
                    $0.matchesTarget(identity.refreshIdentity(for: address))
                }) ?? true, validateTarget(identity.invalidatedTargets[address.sourceIdentifier] != nil) else {
                    throw CurrentWeatherSnapshotStorageError.invalidWriteToken
                }
                let stateURL = orderingStateURL(
                    coordinatedSnapshotURL: coordinatedDestination
                )
                let snapshotData = try loadSnapshotData(
                    at: coordinatedDestination
                )
                var state = try reconcile(
                    identity: &identity, loadedState: try loadOrderingState(at: stateURL),
                    snapshotData: snapshotData,
                    stateURL: stateURL,
                    mayAdoptSnapshotWithoutState: true
                )

                guard state.lastIssuedGeneration < Int64.max else {
                    throw CurrentWeatherSnapshotStorageError
                        .generationExhausted
                }

                let generation = state.lastIssuedGeneration + 1
                state.lastIssuedGeneration = generation
                return try admit(authorization) {
                    try persist(state, to: stateURL)
                    return CurrentWeatherSnapshotWriteToken(
                        address: address, generation: generation,
                        observationEpoch: identity.observationEpoch,
                        targetEpoch: identity.invalidatedTargets[address.sourceIdentifier]
                    )
                }
            }
        }
    }

    /// Compares and atomically replaces one canonical target snapshot.
    ///
    /// The sidecar is first marked with a pending commit, then the canonical
    /// snapshot is replaced, and finally the sidecar is committed. Recovery
    /// accepts only the old or pending snapshot fingerprint; any other pairing
    /// fails closed. The snapshot bytes themselves remain the exact schema-v5
    /// payload produced by Dart or Swift.
    func replace(
        _ data: Data,
        using token: CurrentWeatherSnapshotWriteToken,
        authorization: WidgetPublicationAuthorization? = nil,
        trustedNow: Date? = nil,
        validateTarget: () -> Bool = { true }
    ) throws -> CurrentWeatherSnapshotWriteResult {
        let destination = snapshotURL(for: token.address)
        let candidateOrdering = try decodeSnapshotOrdering(from: data)
        if let source = candidateOrdering.sourceIdentifier,
           source != token.address.sourceIdentifier {
            throw CurrentWeatherSnapshotStorageError.invalidSnapshot
        }
        if case .saved(let regionCode) = token.address, candidateOrdering.regionCode != regionCode {
            throw CurrentWeatherSnapshotStorageError.invalidSnapshot
        }

        return try coordinator.coordinate(
            writingItemAt: destination
        ) { coordinatedDestination in
            try fence.withState { identity in
                guard token.observationEpoch == identity.observationEpoch,
                      token.targetEpoch == identity.invalidatedTargets[token.address.sourceIdentifier],
                      validateTarget()
                else { throw CurrentWeatherSnapshotStorageError.invalidWriteToken }
                let stateURL = orderingStateURL(
                    coordinatedSnapshotURL: coordinatedDestination
                )
                guard let loadedState = try loadOrderingState(at: stateURL) else {
                    throw CurrentWeatherSnapshotStorageError.invalidWriteToken
                }
                let snapshotData = try loadSnapshotData(
                    at: coordinatedDestination
                )
                var state = try reconcile(
                    identity: &identity, loadedState: loadedState,
                    snapshotData: snapshotData,
                    stateURL: stateURL,
                    mayAdoptSnapshotWithoutState: false
                )

                guard
                    token.generation > state.rejectedThroughGeneration,
                    token.generation <= state.lastIssuedGeneration,
                    authorization == nil || token.generation == state.lastIssuedGeneration
                else {
                    throw CurrentWeatherSnapshotStorageError.invalidWriteToken
                }

                if token.address == .currentLocation,
                   let fix = identity.currentLocation,
                   token.generation < (fix.matchingSince ?? fix.changedAtGeneration) ||
                    (fix.regionCode != candidateOrdering.regionCode &&
                     token.generation < (fix.latestFixGeneration ?? fix.changedAtGeneration)) {
                    return .rejected
                }

                if let existing = state.committedSnapshot,
                   !shouldReplace(
                       address: token.address,
                       existing: existing,
                       candidate: candidateOrdering,
                       candidateGeneration: token.generation, trustedNow: trustedNow
                   )
                {
                    // A newer same-township acquisition still advances the
                    // Current Location identity fence even when its older weather
                    // observation cannot replace the canonical snapshot.
                    if token.address == .currentLocation,
                       candidateOrdering.regionCode == existing.regionCode,
                       token.generation > existing.locationGeneration
                    {
                        state.committedSnapshot = existing.withLocationGeneration(
                            token.generation
                        )
                        try admit(authorization) {
                            // A worker may already have recorded a different fix
                            // before fetching its observation. A Home confirmation
                            // must restore forecast eligibility too. Persist the
                            // fix first so a failed sidecar write cannot admit
                            // the intervening move on retry.
                            if authorization == nil, let fix = identity.currentLocation,
                               fix.regionCode != existing.regionCode {
                                try fence.recordCurrentLocation(existing.regionCode,
                                    generation: token.generation, state: &identity)
                            }
                            try persist(state, to: stateURL)
                        }
                    }
                    return .rejected
                }

                let locationGeneration = locationGeneration(
                    address: token.address,
                    existing: state.committedSnapshot,
                    candidate: candidateOrdering,
                    candidateGeneration: token.generation
                )
                let candidateCommit = StoredSnapshotOrdering(
                    snapshotGeneration: token.generation,
                    locationGeneration: locationGeneration,
                    observationTime: candidateOrdering.observationTime,
                    regionCode: candidateOrdering.regionCode,
                    snapshotSHA256: sha256(data),
                    regionChangedAtGeneration: state.committedSnapshot.map {
                        $0.regionCode == candidateOrdering.regionCode
                            ? $0.regionChangedAtGeneration ?? 0
                            : token.generation
                    }
                )

                return try admit(authorization) {
                    let previousRegion = state.committedSnapshot?.regionCode
                        ?? legacyObservation(for: token.address, identity: identity)
                            .flatMap { try? decodeSnapshotOrdering(from: $0).regionCode }
                    state.pendingCommit = candidateCommit
                    try persist(state, to: stateURL)
                    try persister.write(data, to: coordinatedDestination)
                    if token.address == .currentLocation, authorization == nil,
                       (state.committedSnapshot != nil || identity.currentLocation != nil),
                       previousRegion != candidateOrdering.regionCode
                           || identity.currentLocation.map({ $0.regionCode != candidateOrdering.regionCode }) == true {
                        try fence.recordCurrentLocation(candidateOrdering.regionCode,
                                                        generation: token.generation, state: &identity)
                    }
                    if token.address == .currentLocation, previousRegion != candidateOrdering.regionCode {
                        try fence.removeForecast(for: token.address)
                    }
                    state.committedSnapshot = candidateCommit
                    state.pendingCommit = nil
                    try persist(state, to: stateURL)
                    return .written
                }
            }
        }
    }

    func recordCurrentLocation(
        _ regionCode: String?, using token: CurrentWeatherSnapshotWriteToken,
        authorization: WidgetPublicationAuthorization
    ) throws {
        guard token.address == .currentLocation else {
            throw CurrentWeatherSnapshotStorageError.invalidWriteToken
        }
        try fence.withState { identity in
            let stateURL = orderingStateURL(coordinatedSnapshotURL: snapshotURL(for: token.address))
            guard token.observationEpoch == identity.observationEpoch,
                  token.targetEpoch == identity.invalidatedTargets[token.address.sourceIdentifier],
                  case .current(let ordering)? = try loadOrderingState(at: stateURL),
                  token.generation == ordering.lastIssuedGeneration,
                  token.generation > ordering.rejectedThroughGeneration
            else { throw CurrentWeatherSnapshotStorageError.invalidWriteToken }
            try admit(authorization) {
                let matchingSince = ordering.committedSnapshot.flatMap {
                    $0.regionCode == regionCode ? ($0.regionChangedAtGeneration ?? 0) : nil
                }
                guard try fence.recordCurrentLocation(regionCode, generation: token.generation, state: &identity,
                                                      matchingSince: matchingSince)
                else { throw CurrentWeatherSnapshotStorageError.invalidWriteToken }
            }
        }
    }

    func removeAll() throws {
        try coordinator.coordinate(deletingItemAt: snapshotDirectoryURL) { _ in
            try fence.withState { state in
                try fence.invalidate(.init(observations: true, forecasts: true), state: &state)
            }
        }
    }

    func remove(for address: CurrentWeatherSnapshotAddress) throws {
        try fence.withState { state in
            try fence.invalidate(.init(targets: [address.sourceIdentifier]), state: &state)
        }
    }

    func loadObservation(
        for address: CurrentWeatherSnapshotAddress,
        isReadable: (Data) -> Bool = { _ in true }
    ) throws -> Data? {
        try fence.withState { identity in
            if let bytes = try? observation(for: address, identity: &identity)?.data,
               isReadable(bytes) {
                return bytes
            }
            return legacyObservation(for: address, identity: identity).flatMap {
                isReadable($0) ? $0 : nil
            }
        }
    }

    func observationForForecast(
        at address: CurrentWeatherSnapshotAddress,
        refreshIdentity: WeatherRefreshIdentity? = nil,
        following token: CurrentWeatherSnapshotWriteToken? = nil
    ) throws -> (ForecastObservationIdentity, Data)? {
        try fence.withState { identity in
            let actual = identity.refreshIdentity(for: address)
            guard refreshIdentity.map({
                $0.forecastEpoch == actual.forecastEpoch
                    && $0.matchesTarget(actual, allowingLocationGeneration: token?.generation)
            }) ?? true,
                  let observation = try observation(for: address, identity: &identity),
                  try permitsForecast(at: address, observation: observation.data, identity: identity)
            else {
                return nil
            }
            if let token {
                guard token.address == address,
                      token.observationEpoch == actual.observationEpoch,
                      token.targetEpoch == actual.targetEpoch,
                      observation.snapshotGeneration == token.generation else { return nil }
            }
            return (forecastIdentity(for: address, identity: identity, observation: observation),
                    observation.data)
        }
    }

    func publishForecast(
        for token: ForecastObservationIdentity,
        _ publish: (Data) throws -> Bool
    ) throws -> Bool {
        try fence.withState { identity in
            guard let observation = try observation(for: token.address, identity: &identity),
                  try permitsForecast(at: token.address, observation: observation.data, identity: identity),
                  token == forecastIdentity(for: token.address, identity: identity, observation: observation)
            else { return false }
            return try publish(observation.data)
        }
    }

    private func permitsForecast(
        at address: CurrentWeatherSnapshotAddress, observation: Data,
        identity: WeatherPublicationFence.State
    ) throws -> Bool {
        guard address == .currentLocation, let location = identity.currentLocation else { return true }
        return try location.regionCode == decodeSnapshotOrdering(from: observation).regionCode
    }

    private func forecastIdentity(
        for address: CurrentWeatherSnapshotAddress,
        identity: WeatherPublicationFence.State,
        observation: (data: Data, locationGeneration: Int64, snapshotGeneration: Int64)
    ) -> ForecastObservationIdentity {
        ForecastObservationIdentity(
            address: address,
            observationEpoch: identity.observationEpoch,
            targetEpoch: identity.invalidatedTargets[address.sourceIdentifier],
            forecastEpoch: identity.forecastEpoch,
            resolutionGeneration: address == .currentLocation ? identity.currentLocation?.changedAtGeneration : nil,
            locationGeneration: observation.locationGeneration,
            snapshotSHA256: sha256(observation.data)
        )
    }

    private func observation(
        for address: CurrentWeatherSnapshotAddress,
        identity: inout WeatherPublicationFence.State
    ) throws -> (data: Data, locationGeneration: Int64, snapshotGeneration: Int64)? {
        let destination = snapshotURL(for: address)
        let stateURL = orderingStateURL(coordinatedSnapshotURL: destination)
        let data = try loadSnapshotData(at: destination)
        let ordering = try reconcile(
            identity: &identity, loadedState: loadOrderingState(at: stateURL),
            snapshotData: data, stateURL: stateURL, mayAdoptSnapshotWithoutState: true
        )
        if let data {
            return (data, ordering.committedSnapshot?.locationGeneration ?? 0,
                    ordering.committedSnapshot?.snapshotGeneration ?? 0)
        }
        return legacyObservation(for: address, identity: identity).map { ($0, 0, 0) }
    }

    private func legacyObservation(
        for address: CurrentWeatherSnapshotAddress,
        identity: WeatherPublicationFence.State
    ) -> Data? {
        guard identity.invalidatedTargets[address.sourceIdentifier] == nil else { return nil }
        return try? Data(contentsOf: fence.directory.appendingPathComponent("current-weather.json"))
    }

    private func admit<Result>(
        _ authorization: WidgetPublicationAuthorization?,
        _ publish: () throws -> Result
    ) throws -> Result {
        guard let authorization else { return try publish() }
        guard let result = try authorization.publish(publish) else {
            throw CurrentWeatherSnapshotStorageError.invalidWriteToken
        }
        return result
    }

    private var snapshotDirectoryURL: URL { fence.observationDirectory }

    private var orderingDirectoryURL: URL { fence.orderingDirectory }

    private func createDirectories() throws {
        try FileManager.default.createDirectory(
            at: snapshotDirectoryURL,
            withIntermediateDirectories: true
        )
        try FileManager.default.createDirectory(
            at: orderingDirectoryURL,
            withIntermediateDirectories: true
        )
    }

    private func orderingStateURL(
        coordinatedSnapshotURL: URL
    ) -> URL {
        // Keep the coordinator-provided filename in case Foundation redirects
        // the coordinated item, while storing ordering outside the canonical
        // cache directory consumed by WidgetSnapshotStore.
        orderingDirectoryURL.appendingPathComponent(
            coordinatedSnapshotURL.lastPathComponent + ".json"
        )
    }

    private func loadSnapshotData(at url: URL) throws -> Data? {
        guard FileManager.default.fileExists(atPath: url.path) else {
            return nil
        }
        return try Data(contentsOf: url)
    }

    private func loadOrderingState(
        at url: URL
    ) throws -> LoadedOrderingState? {
        guard FileManager.default.fileExists(atPath: url.path) else {
            return nil
        }

        let data = try Data(contentsOf: url)
        let schemaVersion: Int
        do {
            schemaVersion = try JSONDecoder().decode(
                OrderingStateVersion.self,
                from: data
            ).schemaVersion
        } catch {
            throw CurrentWeatherSnapshotStorageError.invalidOrderingState
        }

        do {
            switch schemaVersion {
            case 1:
                let legacy = try JSONDecoder().decode(
                    LegacyOrderingState.self,
                    from: data
                )
                guard legacy.lastIssuedGeneration > 0 else {
                    throw CurrentWeatherSnapshotStorageError
                        .invalidOrderingState
                }
                return .legacy(legacy)
            case 2:
                let state = try JSONDecoder().decode(
                    OrderingState.self,
                    from: data
                )
                try validate(state)
                return .current(state)
            default:
                throw CurrentWeatherSnapshotStorageError
                    .invalidOrderingState
            }
        } catch let error as CurrentWeatherSnapshotStorageError {
            throw error
        } catch {
            throw CurrentWeatherSnapshotStorageError.invalidOrderingState
        }
    }

    private func validate(_ state: OrderingState) throws {
        guard
            state.schemaVersion == 2,
            state.lastIssuedGeneration >= 0,
            state.rejectedThroughGeneration >= 0,
            state.rejectedThroughGeneration <= state.lastIssuedGeneration
        else {
            throw CurrentWeatherSnapshotStorageError.invalidOrderingState
        }

        for ordering in [
            state.committedSnapshot,
            state.pendingCommit,
        ].compactMap({ $0 }) {
            guard
                ordering.snapshotGeneration >= 0,
                ordering.snapshotGeneration <= state.lastIssuedGeneration,
                ordering.locationGeneration >= ordering.snapshotGeneration,
                ordering.locationGeneration <= state.lastIssuedGeneration,
                (0...ordering.locationGeneration).contains(ordering.regionChangedAtGeneration ?? 0),
                ordering.snapshotSHA256.count == 64,
                ordering.snapshotSHA256.allSatisfy({
                    $0.isHexDigit && !$0.isUppercase
                })
            else {
                throw CurrentWeatherSnapshotStorageError
                    .invalidOrderingState
            }
        }
    }

    private func reconcile(
        identity: inout WeatherPublicationFence.State,
        loadedState: LoadedOrderingState?,
        snapshotData: Data?,
        stateURL: URL,
        mayAdoptSnapshotWithoutState: Bool
    ) throws -> OrderingState {
        switch loadedState {
        case nil:
            guard mayAdoptSnapshotWithoutState else {
                throw CurrentWeatherSnapshotStorageError.invalidOrderingState
            }
            let committed = try snapshotData.map {
                try adoptedOrdering(from: $0)
            }
            return OrderingState(
                schemaVersion: 2,
                lastIssuedGeneration:
                    committed?.snapshotGeneration ?? 0,
                rejectedThroughGeneration: 0,
                committedSnapshot: committed,
                pendingCommit: nil
            )

        case .legacy(let legacy):
            let committed = try snapshotData.map {
                try adoptedOrdering(from: $0)
            }
            guard
                (committed?.snapshotGeneration ?? 0)
                    <= legacy.lastIssuedGeneration
            else {
                throw CurrentWeatherSnapshotStorageError.invalidOrderingState
            }
            let migrated = OrderingState(
                schemaVersion: 2,
                lastIssuedGeneration: legacy.lastIssuedGeneration,
                // Tokens issued by the old two-file protocol cannot be proven
                // safe after migration, so only a newly allocated token may
                // commit.
                rejectedThroughGeneration: legacy.lastIssuedGeneration,
                committedSnapshot: committed,
                pendingCommit: nil
            )
            try persist(migrated, to: stateURL)
            return migrated

        case .current(var state):
            if let pending = state.pendingCommit {
                if try snapshotDataMatches(snapshotData, pending) {
                    // The snapshot replacement completed but the final sidecar
                    // update did not. Finish that commit during recovery.
                    if stateURL.lastPathComponent == CurrentWeatherSnapshotAddress.currentLocation.filename + ".json" {
                        let moved = state.committedSnapshot?.regionCode != pending.regionCode
                        if (state.committedSnapshot != nil || identity.currentLocation != nil),
                           moved || identity.currentLocation.map({ $0.regionCode != pending.regionCode }) == true {
                            try fence.recordCurrentLocation(pending.regionCode,
                                generation: pending.snapshotGeneration, state: &identity)
                        }
                        if moved { try fence.removeForecast(for: .currentLocation) }
                    }
                    state.committedSnapshot = pending
                    state.pendingCommit = nil
                    try persist(state, to: stateURL)
                } else if try snapshotDataMatches(
                    snapshotData,
                    state.committedSnapshot
                ) {
                    // The pending marker landed but the snapshot replacement
                    // did not. Fence every already-issued token through that
                    // generation before allowing a fresh acquisition.
                    state.rejectedThroughGeneration = max(
                        state.rejectedThroughGeneration,
                        pending.snapshotGeneration
                    )
                    state.pendingCommit = nil
                    try persist(state, to: stateURL)
                } else {
                    throw CurrentWeatherSnapshotStorageError
                        .invalidOrderingState
                }
            } else if try !snapshotDataMatches(
                snapshotData,
                state.committedSnapshot
            ) {
                throw CurrentWeatherSnapshotStorageError.invalidOrderingState
            }
            return state
        }
    }

    private func snapshotDataMatches(
        _ data: Data?,
        _ ordering: StoredSnapshotOrdering?
    ) throws -> Bool {
        switch (data, ordering) {
        case (nil, nil):
            return true
        case (.some(let data), .some(let ordering)):
            guard sha256(data) == ordering.snapshotSHA256 else {
                return false
            }
            let decoded = try decodeSnapshotOrdering(from: data)
            return decoded.observationTime == ordering.observationTime
                && decoded.regionCode == ordering.regionCode
        case (.none, .some), (.some, .none):
            return false
        }
    }

    private func adoptedOrdering(
        from data: Data
    ) throws -> StoredSnapshotOrdering {
        let decoded = try decodeSnapshotOrdering(from: data)
        let generation = decoded.legacyGeneration ?? 0
        guard generation >= 0 else {
            throw CurrentWeatherSnapshotStorageError.invalidOrderingState
        }
        return StoredSnapshotOrdering(
            snapshotGeneration: generation,
            locationGeneration: generation,
            observationTime: decoded.observationTime,
            regionCode: decoded.regionCode,
            snapshotSHA256: sha256(data),
            regionChangedAtGeneration: nil
        )
    }

    private func persist(
        _ state: OrderingState,
        to url: URL
    ) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try persister.write(encoder.encode(state), to: url)
    }

    private func decodeSnapshotOrdering(
        from data: Data
    ) throws -> SnapshotOrdering {
        do {
            return try JSONDecoder().decode(
                SnapshotOrdering.self,
                from: data
            )
        } catch {
            throw CurrentWeatherSnapshotStorageError.invalidSnapshot
        }
    }

    private func shouldReplace(
        address: CurrentWeatherSnapshotAddress,
        existing: StoredSnapshotOrdering,
        candidate: SnapshotOrdering,
        candidateGeneration: Int64, trustedNow: Date?
    ) -> Bool {
        switch address {
        case .currentLocation:
            guard candidateGeneration >= (existing.regionChangedAtGeneration ?? 0)
            else { return false }
            if candidate.regionCode != existing.regionCode {
                return candidateGeneration > existing.locationGeneration
            }
        case .saved:
            break
        }

        // Only a later generation with a trusted time reference can repair
        // a legacy timestamp that is beyond the two-minute tolerance.
        if let trustedNow, candidateGeneration > existing.snapshotGeneration,
           Double(existing.observationTime) > trustedNow.timeIntervalSince1970 + 120,
           Double(candidate.observationTime) <= trustedNow.timeIntervalSince1970 + 120 { return true }
        if candidate.observationTime != existing.observationTime {
            return candidate.observationTime > existing.observationTime
        }
        return candidateGeneration > existing.snapshotGeneration
    }

    private func locationGeneration(
        address: CurrentWeatherSnapshotAddress,
        existing: StoredSnapshotOrdering?,
        candidate: SnapshotOrdering,
        candidateGeneration: Int64
    ) -> Int64 {
        guard
            address == .currentLocation,
            let existing,
            candidate.regionCode == existing.regionCode
        else {
            return candidateGeneration
        }
        return max(existing.locationGeneration, candidateGeneration)
    }

    private func sha256(_ data: Data) -> String {
        SHA256.hash(data: data)
            .map { String(format: "%02x", $0) }
            .joined()
    }
}

private extension CurrentWeatherSnapshotStorage {
    enum LoadedOrderingState {
        case legacy(LegacyOrderingState)
        case current(OrderingState)
    }

    struct OrderingStateVersion: Decodable {
        let schemaVersion: Int
    }

    struct LegacyOrderingState: Decodable {
        let schemaVersion: Int
        let lastIssuedGeneration: Int64
    }

    struct OrderingState: Codable {
        let schemaVersion: Int
        var lastIssuedGeneration: Int64
        var rejectedThroughGeneration: Int64
        var committedSnapshot: StoredSnapshotOrdering?
        var pendingCommit: StoredSnapshotOrdering?
    }

    struct StoredSnapshotOrdering: Codable {
        let snapshotGeneration: Int64
        let locationGeneration: Int64
        let observationTime: Int64
        let regionCode: String
        let snapshotSHA256: String
        let regionChangedAtGeneration: Int64?

        func withLocationGeneration(
            _ generation: Int64
        ) -> StoredSnapshotOrdering {
            StoredSnapshotOrdering(
                snapshotGeneration: snapshotGeneration,
                locationGeneration: generation,
                observationTime: observationTime,
                regionCode: regionCode,
                snapshotSHA256: snapshotSHA256,
                regionChangedAtGeneration: regionChangedAtGeneration
            )
        }
    }

    struct SnapshotOrdering: Decodable {
        let observationTime: Int64
        let regionCode: String
        let legacyGeneration: Int64?
        let sourceIdentifier: String?

        private enum CodingKeys: String, CodingKey {
            case observationTime
            case sourceIdentifier
            case regionCode
            case legacyGeneration = "_dpipStorageWriteGeneration"
        }
    }
}
