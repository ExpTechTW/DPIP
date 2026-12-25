import CryptoKit
import Foundation

struct RadarStoredObservation: Sendable {
    let observation: RadarObservation
    let downloadCompletedAt: Date
    let committedAt: Date
    let png: Data
    let imagery: RadarImagery
}

struct RadarObservationStore: Sendable {
    static let maximumRecordBytes = WeatherImageryObservationFiles.maximumRecordBytes
    static let maximumStorageBytes = WeatherImageryObservationFiles.maximumStorageBytes

    private static let maximumAttemptBytes = 4 * 1024
    private static let magic = Data("DPRO".utf8)
    private static let schemaVersion = 1
    private static let digestBytes = SHA256.Digest.byteCount
    private static let product = "radar"
    let serverHold: RadarServerHold
    private let files: WeatherImageryObservationFiles

    init(containerURL: URL) {
        serverHold = RadarServerHold(containerURL: containerURL)
        files = WeatherImageryObservationFiles(containerURL: containerURL, namespace: "RadarWidget")
    }

    /// Up to two validated records ordered by exact observation seconds.
    func loadRecent() throws -> [RadarStoredObservation] {
        try files.slots.compactMap { try readSlot($0) }.sorted {
            $0.observation.observedAtUnixSeconds > $1.observation.observedAtUnixSeconds
        }
    }

    func loadLatest(
        forDisplayOnly: Bool = false,
        accepting: (RadarObservation) -> Bool = { _ in true }
    ) throws -> RadarStoredObservation? {
        var latest: RadarStoredObservation?
        for slot in files.slots {
            // A reader may still display the other validated slot. A writer
            // must not proceed if it cannot tell which slot is safe to replace.
            let candidate: RadarStoredObservation?
            do {
                candidate = try readSlot(slot)
            } catch where forDisplayOnly {
                continue
            }
            if let record = candidate, accepting(record.observation),
               record.observation.observedAtUnixSeconds > (latest?.observation.observedAtUnixSeconds ?? 0) {
                latest = record
            }
        }
        return latest
    }

    private var attempt: URL { files.coordinationDirectory.appendingPathComponent("refresh.json") }
    private var pendingAttempt: URL { files.coordinationDirectory.appendingPathComponent("refresh.pending") }

    func loadAttemptState() throws -> Data? {
        try files.readRecord(at: attempt, maximumBytes: Self.maximumAttemptBytes)
    }

    func tryAcquireWriter() throws -> Writer? {
        guard let lock = try files.tryAcquireWriter() else { return nil }
        return Writer(store: self, lock: lock)
    }

    @discardableResult
    func save(_ mosaic: RadarMosaic, downloadCompletedAt: Date, committedAt: Date) throws -> Bool {
        guard let writer = try tryAcquireWriter() else { throw POSIXError(.EWOULDBLOCK) }
        try writer.recoverAbandonedWrites()
        return try writer.save(mosaic, downloadCompletedAt: downloadCompletedAt, committedAt: committedAt)
    }

    final class Writer {
        private let store: RadarObservationStore
        private let lock: WeatherImageryWriterLock

        fileprivate init(store: RadarObservationStore, lock: WeatherImageryWriterLock) {
            self.store = store
            self.lock = lock
        }

        func recoverAbandonedWrites() throws {
            try store.files.recoverAbandonedObservation()
            try store.files.removePending(at: store.pendingAttempt)
        }

        func prepareObservationWrite() throws {
            try store.files.prepareObservationWrite()
        }

        func writeAttemptState(_ data: Data) throws {
            guard data.count <= RadarObservationStore.maximumAttemptBytes else {
                throw WeatherImageryObservationStoreError.recordTooLarge
            }
            defer { try? store.files.removePending(at: store.pendingAttempt) }
            try data.write(to: store.pendingAttempt, options: .withoutOverwriting)
            try WeatherImageryObservationFiles.rename(store.pendingAttempt, to: store.attempt)
        }

        @discardableResult
        func save(
            _ mosaic: RadarMosaic,
            downloadCompletedAt: Date,
            committedAt: Date,
            accepting: (RadarObservation) -> Bool = { _ in true },
            publish: (() throws -> Void) throws -> Void = { try $0() }
        ) throws -> Bool {
            try Task.checkCancellation()
            let record = try RadarObservationStore.makeRecord(
                mosaic, downloadCompletedAt: downloadCompletedAt, committedAt: committedAt
            )
            var newest: (index: Int, timestamp: Int64)?
            let slots = store.files.slots
            for (index, slot) in slots.enumerated() {
                if let record = try store.readSlot(slot), accepting(record.observation),
                   record.observation.observedAtUnixSeconds > (newest?.timestamp ?? 0) {
                    newest = (index, record.observation.observedAtUnixSeconds)
                }
            }
            guard mosaic.observation.observedAtUnixSeconds > (newest?.timestamp ?? 0) else { return false }
            let destination = slots[newest?.index == 0 ? 1 : 0]
            try store.files.prepareObservationWrite()
            try store.files.publish(record, to: destination, publish: publish)
            return true
        }
    }

    private func readSlot(_ slot: URL) throws -> RadarStoredObservation? {
        guard let bytes = try files.readRecord(at: slot) else { return nil }
        return autoreleasepool { Self.decodeRecord(bytes) }
    }

    // DPRO v1: magic, UInt32 big-endian metadata length, JSON, PNG, and a
    // SHA-256 of the preceding bytes (including metadata and payload).
    private static func makeRecord(
        _ mosaic: RadarMosaic, downloadCompletedAt: Date, committedAt: Date
    ) throws -> Data {
        guard downloadCompletedAt.timeIntervalSince1970.isFinite, committedAt.timeIntervalSince1970.isFinite else {
            throw WeatherImageryObservationStoreError.invalidDates
        }
        let metadata = Metadata(
            schemaVersion: schemaVersion, product: product, gridRevision: WeatherImageryGrid.revision,
            node: mosaic.observation.sourceNode, observedAtUnixSeconds: mosaic.observation.observedAtUnixSeconds,
            downloadCompletedAt: downloadCompletedAt, committedAt: committedAt, pngByteCount: mosaic.png.count,
            isEmpty: mosaic.imagery.isEmpty
        )
        let json = try JSONEncoder().encode(metadata)
        let length = 8 + json.count + mosaic.png.count + digestBytes
        guard json.count <= WeatherImageryObservationFiles.maximumMetadataBytes, length <= maximumRecordBytes else {
            throw WeatherImageryObservationStoreError.recordTooLarge
        }

        var record = Data(capacity: length)
        record.append(magic)
        var jsonLength = UInt32(json.count).bigEndian
        withUnsafeBytes(of: &jsonLength) { record.append(contentsOf: $0) }
        record.append(json)
        record.append(mosaic.png)
        let digest = SHA256.hash(data: record)
        record.append(contentsOf: digest)
        return record
    }

    private static func decodeRecord(_ record: Data) -> RadarStoredObservation? {
        guard ((8 + digestBytes + 2)...maximumRecordBytes).contains(record.count), record.starts(with: magic) else {
            return nil
        }
        let jsonLength = record[4..<8].reduce(0) { ($0 << 8) | Int($1) }
        let pngStart = 8 + jsonLength
        let digestStart = record.count - digestBytes
        guard (1...WeatherImageryObservationFiles.maximumMetadataBytes).contains(jsonLength), pngStart < digestStart,
              SHA256.hash(data: record.prefix(digestStart)).elementsEqual(record.suffix(digestBytes)),
              let metadata = try? JSONDecoder().decode(Metadata.self, from: record[8..<pngStart]),
              metadata.schemaVersion == schemaVersion, metadata.product == product,
              metadata.gridRevision == WeatherImageryGrid.revision, metadata.pngByteCount == digestStart - pngStart,
              metadata.downloadCompletedAt.timeIntervalSince1970.isFinite,
              metadata.committedAt.timeIntervalSince1970.isFinite,
              let observation = RadarObservation(observedAtUnixSeconds: metadata.observedAtUnixSeconds,
                                                 sourceNode: metadata.node) else { return nil }
        let png = Data(record[pngStart..<digestStart])
        guard let rgba = RadarPNG.decode(png),
              RadarPixels.isEmpty(rgba) == metadata.isEmpty,
              let imagery = RadarImagery(rgba: rgba, png: png, isEmpty: metadata.isEmpty) else { return nil }
        return RadarStoredObservation(
            observation: observation, downloadCompletedAt: metadata.downloadCompletedAt, committedAt: metadata.committedAt,
            png: png, imagery: imagery
        )
    }

    private struct Metadata: Codable {
        let schemaVersion: Int
        let product: String
        let gridRevision: Int
        let node: RadarSourceNode
        let observedAtUnixSeconds: Int64
        let downloadCompletedAt: Date
        let committedAt: Date
        let pngByteCount: Int
        let isEmpty: Bool
    }
}
