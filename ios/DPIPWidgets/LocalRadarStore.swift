import CryptoKit
import Foundation

/// Only a configuration authority may reconcile the complete active set.
/// Refresh callers receive a lease and can never create or renew one.
struct LocalRadarLease: Equatable, Codable, Sendable {
    let configuration: UUID
    let generation: UUID
    let region: String
    let slot: Int
    let epoch: UUID
    let catalogEpoch: UUID?
    var inventoryEpoch: UUID?
    var isCurrent: Bool { region == "current-location" }

    func valid(in state: WeatherPublicationFence.State) -> Bool {
        inventoryEpoch == state.radarInventoryEpoch
            && catalogEpoch == (isCurrent ? state.radarAuthorization : state.invalidatedTargets["region:\(region)"])
    }
}

struct LocalRadarStore: Sendable {
    typealias Files = WeatherImageryObservationFiles
    typealias Lease = LocalRadarLease
    static let capacity = 8
    static let recordLimit = 60 * 1024
    private static let registryLimit = 32 * 1024
    private static let registryName = "owners.json"
    let containerURL: URL
    let resolver: WidgetTownshipResolver
    private let catalog: @Sendable () -> WidgetLocationCatalog?
    private let registry: Files
    private var fence: WeatherPublicationFence { .init(containerURL: containerURL) }

    init(containerURL: URL, resolver: WidgetTownshipResolver,
         catalog: (@Sendable () -> WidgetLocationCatalog?)? = nil) {
        self.containerURL = containerURL
        self.resolver = resolver
        self.catalog = catalog ?? { WidgetLocationCatalogStore(containerURL: containerURL).load() }
        registry = Files(containerURL: containerURL, namespace: "LocalRadarWidget")
    }

    func files(_ slot: Int) -> Files {
        Files(containerURL: containerURL, namespace: "LocalRadarWidget/slot-\(slot)")
    }

    private func owners() throws -> [Lease] {
        let url = registry.coordinationDirectory.appendingPathComponent(Self.registryName)
        guard let bytes = try registry.readRecord(at: url, maximumBytes: Self.registryLimit) else { return [] }
        let owners = try JSONDecoder().decode([Lease].self, from: bytes)
        guard owners.count <= 64, Set(owners.map(\.configuration)).count == owners.count,
              owners.allSatisfy({ (0..<Self.capacity).contains($0.slot)
                  && ($0.isCurrent || WidgetResolvedWeatherLocationValidation.isValidRegionCode($0.region)) }) else {
            throw WeatherImageryObservationStoreError.invalidStorageItem
        }
        return owners
    }

    func resolve(_ target: WidgetLocationTarget, in catalog: WidgetLocationCatalog?) -> WidgetTownship? {
        guard let location = SavedWidgetLocationResolver(catalog: catalog).resolve(target: target),
              let town = resolver.directory.township(regionCode: location.regionCode),
              resolver.boundaries.shape(regionCode: location.regionCode) != nil else { return nil }
        return town
    }

    func beginInventory() throws -> UUID {
        try fence.withState { state in
            let ticket = UUID()
            state.radarInventoryQuery = ticket
            try fence.persist(state)
            return ticket
        }
    }

    /// Call on every configuration or catalog change, including removals.
    /// Keep surviving owners stable. A new configuration never inherits an
    /// old publication grant, even if the same township is selected again.
    func reconcile(_ targets: [UUID: WidgetLocationTarget], currentAuthorized: Bool = false, ticket: UUID? = nil) throws -> [UUID: Lease] {
        try registry.transaction {
            let previous = try owners()
            let active = try fence.withState { state in
                if let ticket, state.radarInventoryQuery != ticket { throw RefreshError.obsolete }
                return try update(targets, previous: previous, state: &state, currentAuthorized: currentAuthorized)
            }
            // Reclaim inactive slots only while their own writer is idle.
            let retained = Set(active.filter { previous.contains($0) }.map(\.slot))
            for slot in 0..<Self.capacity where !retained.contains(slot) {
                let bucket = files(slot)
                guard let lock = try? bucket.tryAcquireWriter() else { continue }
                withExtendedLifetime(lock) {
                    for url in bucket.slots { try? bucket.removePending(at: url) }
                }
            }
            return Dictionary(uniqueKeysWithValues: active.map { ($0.configuration, $0) })
        }
    }

    private func update(_ targets: [UUID: WidgetLocationTarget], previous old: [Lease],
                        state: inout WeatherPublicationFence.State, currentAuthorized: Bool) throws -> [Lease] {
        let snapshot = catalog()
        let valid = targets.compactMapValues { target -> String? in
            if target == .currentLocation && currentAuthorized { return "current-location" }
            return resolve(target, in: snapshot)?.regionCode
        }
        var active = old.filter {
            // A missing catalog is not proof that a saved location was
            // removed. Preserve its slot, but town() still fails closed.
            let preserved = snapshot == nil && !$0.isCurrent
                && targets[$0.configuration] == .saved(regionCode: $0.region)
            return (preserved || valid[$0.configuration] == $0.region) && $0.valid(in: state)
        }
        let occupied = Set(active.map(\.slot))
        // Never evict an active target to admit a ninth. Retire missing
        // owners immediately, even if their old writer is still running.
        var available = (0..<Self.capacity).filter { !occupied.contains($0) }
        for id in valid.keys.sorted(by: { $0.uuidString < $1.uuidString }) where active.count < 64 {
            guard let region = valid[id], !active.contains(where: { $0.configuration == id }) else { continue }
            let shared = active.first { $0.region == region }
            guard let slot = shared?.slot ?? available.first else { continue }
            if shared == nil { available.removeFirst() }
            active.append(Lease(configuration: id, generation: UUID(), region: region,
                                slot: slot, epoch: shared?.epoch ?? UUID(),
                                catalogEpoch: region == "current-location" ? state.radarAuthorization : state.invalidatedTargets["region:\(region)"],
                                inventoryEpoch: state.radarInventoryEpoch))
        }
        if state.radarSlot != nil && !active.contains(where: { $0.isCurrent && old.contains($0) }) {
            try fence.discardPrivateRadar(&state)
            try fence.persist(state)
        }
        if old != active {
            try registry.replaceState(JSONEncoder().encode(active), named: Self.registryName, limit: Self.registryLimit)
        }
        return active
    }

    func revokeCurrent() throws {
        try fence.withState { state in
            state.radarAuthorization = UUID()
            state.radarRequest = nil
            try fence.persist(state)
            try fence.discardPrivateRadar(&state)
            try fence.persist(state)
        }
    }

    // Reserve before starting Core Location, not when a delayed fix arrives.
    func beginLocation(_ owner: Lease) throws -> UUID {
        try fence.withState { state in
            guard owner.isCurrent, owner.valid(in: state), try owners().contains(owner) else {
                throw RefreshError.obsolete
            }
            let token = UUID()
            state.radarOwner = owner.epoch
            state.radarRequest = token
            state.radarSlot = owner.slot
            try fence.persist(state)
            return token
        }
    }

    func hasCurrentOwner(_ owner: Lease, fix: RadarFix) -> Bool {
        (try? fence.withState { state in
            guard fix.matches(state, owner: owner) else { return false }
            return try owners().contains { $0.isCurrent && $0.slot == owner.slot && $0.epoch == owner.epoch
                && $0.valid(in: state) }
        }) == true
    }

    func authorized(_ owner: Lease, fix: RadarFix?) -> Bool {
        guard owner.isCurrent else { return fix == nil && town(owner) != nil }
        guard let fix, fix.allowed() else { return false }
        return (try? fence.withState { state in
            guard fix.matches(state, owner: owner) else { return false }
            return try owners().contains(owner)
        }) == true
    }

    func town(_ owner: Lease) -> WidgetTownship? {
        try? fence.withState { state in
            guard !owner.isCurrent, try owners().contains(owner), owner.valid(in: state)
            else { return nil }
            return resolve(.saved(regionCode: owner.region), in: catalog())
        }
    }

    func acquire(_ owner: Lease, fix: RadarFix? = nil) throws -> Writer? {
        guard authorized(owner, fix: fix) else { throw RefreshError.obsolete }
        // An A → B → A transition can move A to a different slot before
        // its previous transfer drains. Both stable locks are nonblocking.
        guard let regionLock = try registry.tryAcquireWriter(named: "town-\(owner.region).lock"),
              let lock = try files(owner.slot).tryAcquireWriter() else { return nil }
        let writer = Writer(store: self, lease: owner, fix: fix, locks: [regionLock, lock])
        guard authorized(owner, fix: fix) else { throw RefreshError.obsolete }
        try registry.transaction { try registry.recoverAbandonedObservation() }
        return writer
    }

    private struct Header: Codable {
        let epoch: UUID
        let region: String
        let source: LocalRadarSource
        let timestamp: Int64
        let node: RadarSourceNode
    }

    private static let magic = Data("DPL1".utf8)

    private func decode(_ bytes: Data, owner: Lease, source: LocalRadarSource) -> LocalRadarObservation? {
        let end = bytes.count - SHA256.Digest.byteCount
        guard end > 8, bytes.starts(with: Self.magic),
              SHA256.hash(data: bytes.prefix(end)).elementsEqual(bytes[end...]) else { return nil }
        let start = 8 + bytes[4..<8].reduce(0) { ($0 << 8) | Int($1) }
        guard start < end, start <= 8 + Files.maximumMetadataBytes,
              let header = try? JSONDecoder().decode(Header.self, from: bytes[8..<start]),
              header.epoch == owner.epoch, header.region == owner.region, header.source == source.storageIdentity(privateLocation: owner.isCurrent),
              header.node == RadarTileClient.sourceNode,
              let observation = RadarObservation(observedAtUnixSeconds: header.timestamp, sourceNode: header.node)
        else { return nil }
        return LocalRadarObservation(source: source, observation: observation, png: Data(bytes[start..<end]))
    }

    private func latest(_ owner: Lease, source: LocalRadarSource, at now: Date) throws -> (URL, LocalRadarObservation)? {
        let bucket = files(owner.slot)
        var best: (URL, LocalRadarObservation)?
        for url in bucket.slots {
            guard let bytes = try bucket.readRecord(at: url, maximumBytes: Self.recordLimit),
                  let record = autoreleasepool(invoking: { decode(bytes, owner: owner, source: source) }),
                  RadarRefreshPolicy().accepts(record.observation, at: now),
                  record.observation.observedAtUnixSeconds > (best?.1.observation.observedAtUnixSeconds ?? 0)
            else { continue }
            best = (url, record)
        }
        return best
    }

    func expired(_ owner: Lease, source: LocalRadarSource, at now: Date, fix: RadarFix?) -> Bool {
        guard authorized(owner, fix: fix), fix == nil || fix?.source == source else { return false }
        let bucket = files(owner.slot)
        return bucket.slots.contains { url in
            guard let data = try? bucket.readRecord(at: url, maximumBytes: Self.recordLimit),
                  let record = decode(data, owner: owner, source: source) else { return false }
            return now.timeIntervalSince(record.observation.observedAt) >= RadarRefreshPolicy().hardExpiry
        }
    }

    func cached(_ owner: Lease, source: LocalRadarSource, at now: Date, fix: RadarFix? = nil) throws -> LocalRadarObservation? {
        guard authorized(owner, fix: fix), fix == nil || fix?.source == source else { return nil }
        let record = try latest(owner, source: source, at: now)?.1
        return authorized(owner, fix: fix) ? record : nil
    }

    final class Writer {
        private let store: LocalRadarStore
        private let lease: Lease
        private let fix: RadarFix?
        private let locks: [WeatherImageryWriterLock]
        private var bucket: Files { store.files(lease.slot) }

        fileprivate init(store: LocalRadarStore, lease: Lease, fix: RadarFix?, locks: [WeatherImageryWriterLock]) {
            self.store = store
            self.lease = lease
            self.fix = fix
            self.locks = locks
        }

        private struct Attempt: Codable {
            let epoch: UUID
            let state: WeatherImageryAttemptState
        }

        func attempt() throws -> WeatherImageryAttemptState {
            let url = bucket.coordinationDirectory.appendingPathComponent("refresh.json")
            guard let bytes = try bucket.readRecord(at: url, maximumBytes: 4096),
                  let attempt = try? JSONDecoder().decode(Attempt.self, from: bytes),
                  attempt.epoch == lease.epoch else { return .init() }
            return .read(try JSONEncoder().encode(attempt.state))
        }

        func write(_ state: WeatherImageryAttemptState) throws {
            try store.registry.transaction {
                guard try store.owners().contains(where: { $0.epoch == lease.epoch }) else { throw RefreshError.obsolete }
                let attempt = Attempt(epoch: lease.epoch, state: state)
                try bucket.replaceState(JSONEncoder().encode(attempt), named: "refresh.json")
            }
        }

        func save(_ record: LocalRadarObservation, at now: Date, authorizing owners: [UUID: Lease],
                  publish: @escaping (Set<UUID>, () throws -> Void) throws -> Void) throws -> Bool {
            try Task.checkCancellation()
            let header = Header(epoch: lease.epoch, region: lease.region, source: record.source.storageIdentity(privateLocation: lease.isCurrent),
                                timestamp: record.observation.observedAtUnixSeconds, node: record.observation.sourceNode)
            let json = try JSONEncoder().encode(header)
            guard json.count <= Files.maximumMetadataBytes,
                  8 + json.count + record.png.count + SHA256.Digest.byteCount <= LocalRadarStore.recordLimit else {
                throw WeatherImageryObservationStoreError.recordTooLarge
            }
            var data = LocalRadarStore.magic
            withUnsafeBytes(of: UInt32(json.count).bigEndian) { data.append(contentsOf: $0) }
            data.append(json)
            data.append(record.png)
            data.append(contentsOf: SHA256.hash(data: data))
            let best = try store.latest(lease, source: record.source, at: now)
            guard record.observation.observedAtUnixSeconds > (best?.1.observation.observedAtUnixSeconds ?? 0) else {
                return false
            }
            // Never accumulate a trail of prior positions.
            let destination = bucket.slots[!lease.isCurrent && best?.0 == bucket.slots[0] ? 1 : 0]
            // One local pending record across all eight buckets, even after
            // a crash. The registry lock never spans network or compression.
            try store.registry.transaction {
                try store.registry.recoverAbandonedObservation()
                try store.registry.prepareObservationWrite()
                try bucket.prepareDirectory()
                try store.fence.withState { state in
                    if lease.isCurrent {
                        guard let fix, fix.matches(state, owner: lease), fix.source == record.source,
                              try store.owners().contains(where: { $0.epoch == lease.epoch && $0.isCurrent })
                        else { throw RefreshError.obsolete }
                    }
                    try store.registry.publish(data, to: destination, privateLocation: lease.isCurrent) { rename in
                        let active = try store.owners()
                        guard lease.valid(in: state), record.source.zoom == 9,
                              RadarRefreshPolicy().accepts(record.observation, at: now)
                        else { throw RefreshError.obsolete }
                        if lease.isCurrent {
                            guard let fix, fix.matches(state, owner: lease), fix.source == record.source
                            else { throw RefreshError.obsolete }
                        } else {
                            guard fix == nil,
                                  let town = store.resolve(.saved(regionCode: lease.region), in: store.catalog()),
                                  town.longitude == record.source.longitude, town.latitude == record.source.latitude
                            else { throw RefreshError.obsolete }
                        }
                        let valid = owners.filter { _, owner in
                            owner.epoch == lease.epoch && owner.slot == lease.slot && owner.region == lease.region
                                && active.contains(owner)
                        }
                        guard !valid.isEmpty else { throw RefreshError.obsolete }
                        try publish(Set(valid.keys)) {
                            if let fix, !fix.allowed() { throw RefreshError.obsolete }
                            try rename()
                        }
                    }
                }
            }
            return true
        }
    }
}
