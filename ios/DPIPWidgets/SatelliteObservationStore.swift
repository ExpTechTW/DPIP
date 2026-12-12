import CoreGraphics
import CryptoKit
import Foundation
import UniformTypeIdentifiers

struct SatelliteStoredObservation: Sendable {
    let observation: SatelliteObservation
    let downloadCompletedAt: Date
    let committedAt: Date
    let png: Data
    let imagery: SatelliteImagery
}

typealias SatelliteObservationStoreError = WeatherImageryObservationStoreError

/// Slots are immutable once published. A reader can open the old or new
/// inode during a rename. Every writer holds the same App Group flock from
/// recovery and revalidation through publication.
struct SatelliteObservationStore: Sendable {
    static let maximumRecordBytes = WeatherImageryObservationFiles.maximumRecordBytes
    static let maximumStorageBytes = WeatherImageryObservationFiles.maximumStorageBytes

    private static let format = Data("DPSO".utf8)
    private static let schemaVersion = 1
    private static let maximumMetadataBytes = WeatherImageryObservationFiles.maximumMetadataBytes
    private static let maximumAttemptStateBytes = 16 * 1024

    private let files: WeatherImageryObservationFiles

    init(containerURL: URL) {
        files = WeatherImageryObservationFiles(containerURL: containerURL, namespace: "SatelliteWidget")
    }

    func loadRecent() throws -> [SatelliteStoredObservation] {
        try files.slots.compactMap { try readSlot($0) }.sorted {
            $0.observation.observedAtUnixSeconds > $1.observation.observedAtUnixSeconds
        }
    }

    func loadLatest(
        accepting: (SatelliteObservation) -> Bool = { _ in true }
    ) throws -> SatelliteStoredObservation? {
        let records = try files.slots.map { try readSlot($0) }
        return records.compactMap { $0 }.filter { accepting($0.observation) }.max {
            $0.observation.observedAtUnixSeconds < $1.observation.observedAtUnixSeconds
        }
    }

    func tryAcquireWriter() throws -> Writer? {
        guard let lock = try files.tryAcquireWriter() else { return nil }
        return Writer(store: self, lock: lock)
    }

    // The writer publishes by rename, so a contending reader sees a complete
    // reservation or recovery decision without acquiring the writer lock.
    func loadAttemptState() throws -> Data? {
        guard let attributes = try files.attributes(at: attemptState) else { return nil }
        guard attributes[.type] as? FileAttributeType == .typeRegular else {
            throw SatelliteObservationStoreError.invalidStorageItem
        }
        let file = try FileHandle(forReadingFrom: attemptState)
        defer { try? file.close() }
        return try file.read(upToCount: Self.maximumAttemptStateBytes + 1)
    }

    private var attemptState: URL {
        files.coordinationDirectory.appendingPathComponent("refresh.json")
    }

    /// Scoped ownership of an open file description. Closing it also releases
    /// the lock on normal teardown. The kernel closes it on process exit.
    final class Writer {
        private let store: SatelliteObservationStore
        private let lock: WeatherImageryWriterLock

        fileprivate init(store: SatelliteObservationStore, lock: WeatherImageryWriterLock) {
            self.store = store
            self.lock = lock
        }

        private var attemptPending: URL { store.files.coordinationDirectory.appendingPathComponent("refresh.pending") }

        func recoverAbandonedWrites() throws {
            try store.files.recoverAbandonedObservation()
            try store.files.removePending(at: attemptPending)
        }

        func prepareObservationWrite() throws {
            try store.files.prepareObservationWrite()
        }

        func writeAttemptState(_ data: Data) throws {
            guard data.count <= SatelliteObservationStore.maximumAttemptStateBytes else {
                throw SatelliteObservationStoreError.recordTooLarge
            }
            defer { try? store.files.removePending(at: attemptPending) }
            try data.write(to: attemptPending, options: .withoutOverwriting)
            try WeatherImageryObservationFiles.rename(attemptPending, to: store.attemptState)
        }

        /// Revalidate the slots while still owning the writer lock. A failed
        /// write or final publication check leaves the newest usable slot intact.
        @discardableResult
        func save(
            _ mosaic: SatelliteMosaic,
            downloadCompletedAt: Date,
            committedAt: Date,
            accepting: (SatelliteObservation) -> Bool = { _ in true },
            publish: (() throws -> Void) throws -> Void = { try $0() }
        ) throws -> Bool {
            try Task.checkCancellation()
            let record = try SatelliteObservationStore.makeRecord(
                mosaic, downloadCompletedAt: downloadCompletedAt, committedAt: committedAt
            )
            let slots = store.files.slots
            let records = try slots.map { try store.readSlot($0) }
            let newest = records.indices.filter { index in
                records[index].map { accepting($0.observation) } ?? false
            }.max {
                (records[$0]?.observation.observedAtUnixSeconds ?? 0)
                    < (records[$1]?.observation.observedAtUnixSeconds ?? 0)
            }
            if let newest, let current = records[newest],
               current.observation.observedAtUnixSeconds >= mosaic.observation.observedAtUnixSeconds {
                return false
            }
            let destination = slots[newest == 0 ? 1 : 0]

            try store.files.publish(record, to: destination, publish: publish)
            return true
        }
    }

    @discardableResult
    func save(_ mosaic: SatelliteMosaic, downloadCompletedAt: Date, committedAt: Date) throws -> Bool {
        guard let writer = try tryAcquireWriter() else { throw POSIXError(.EWOULDBLOCK) }
        try writer.recoverAbandonedWrites()
        try writer.prepareObservationWrite()
        return try writer.save(mosaic, downloadCompletedAt: downloadCompletedAt, committedAt: committedAt)
    }

    private func readSlot(_ slot: URL) throws -> SatelliteStoredObservation? {
        guard let bytes = try files.readRecord(at: slot) else { return nil }
        return autoreleasepool { Self.decodeRecord(bytes) }
    }

    // Record format: DPSO magic, four-byte big-endian JSON length, JSON, PNG.
    private static func makeRecord(
        _ mosaic: SatelliteMosaic,
        downloadCompletedAt: Date,
        committedAt: Date
    ) throws -> Data {
        guard datesAreValid(downloadCompletedAt: downloadCompletedAt, committedAt: committedAt) else {
            throw SatelliteObservationStoreError.invalidDates
        }
        guard mosaic.png.count <= maximumRecordBytes - 8 else {
            throw SatelliteObservationStoreError.recordTooLarge
        }
        let metadata = Metadata(
            schemaVersion: schemaVersion, tileGridRevision: SatelliteTileGrid.revision,
            node: SatelliteObservation.node, channel: SatelliteObservation.channel,
            style: SatelliteObservation.style, observedAtUnixSeconds: mosaic.observation.observedAtUnixSeconds,
            downloadCompletedAt: downloadCompletedAt, committedAt: committedAt,
            width: SatelliteTileGrid.size, height: SatelliteTileGrid.size,
            pngByteCount: mosaic.png.count, pngSHA256: mosaic.imagery.revision
        )
        let json = try JSONEncoder().encode(metadata)
        let length = 8 + json.count + mosaic.png.count
        guard json.count <= maximumMetadataBytes, length <= maximumRecordBytes else {
            throw SatelliteObservationStoreError.recordTooLarge
        }

        var bytes = Data(capacity: length)
        bytes.append(format)
        var jsonLength = UInt32(json.count).bigEndian
        withUnsafeBytes(of: &jsonLength) { bytes.append(contentsOf: $0) }
        bytes.append(json)
        bytes.append(mosaic.png)
        return bytes
    }

    private static func decodeRecord(_ bytes: Data) -> SatelliteStoredObservation? {
        guard (8...maximumRecordBytes).contains(bytes.count), bytes.starts(with: format) else { return nil }
        let jsonLength = bytes[4..<8].reduce(0) { ($0 << 8) | Int($1) }
        let pngStart = 8 + jsonLength
        guard (1...maximumMetadataBytes).contains(jsonLength), pngStart < bytes.count,
              let metadata = try? JSONDecoder().decode(Metadata.self, from: bytes[8..<pngStart]),
              metadata.schemaVersion == schemaVersion, metadata.tileGridRevision == SatelliteTileGrid.revision,
              metadata.node == SatelliteObservation.node, metadata.channel == SatelliteObservation.channel,
              metadata.style == SatelliteObservation.style,
              let observation = SatelliteObservation(observedAtUnixSeconds: metadata.observedAtUnixSeconds),
              datesAreValid(downloadCompletedAt: metadata.downloadCompletedAt, committedAt: metadata.committedAt),
              metadata.width == SatelliteTileGrid.size, metadata.height == SatelliteTileGrid.size,
              metadata.pngByteCount == bytes.count - pngStart else { return nil }

        let png = bytes[pngStart...]
        guard Data(SHA256.hash(data: png)) == metadata.pngSHA256,
              let image = WeatherImageryImageCodec.decodeImage(png, type: .png, size: SatelliteTileGrid.size),
              image.bitsPerComponent == 8,
              image.colorSpace?.name == CGColorSpace.sRGB,
              [.premultipliedFirst, .premultipliedLast, .first, .last].contains(image.alphaInfo) else { return nil }
        // Normalize the Data indices for the caller. This initializer shares
        // the slice's backing storage until either value is mutated.
        return SatelliteStoredObservation(
            observation: observation, downloadCompletedAt: metadata.downloadCompletedAt,
            committedAt: metadata.committedAt, png: Data(png),
            imagery: SatelliteImagery(image: image, revision: metadata.pngSHA256)
        )
    }

    private static func datesAreValid(downloadCompletedAt: Date, committedAt: Date) -> Bool {
        // The device wall clock may change between these diagnostic samples.
        downloadCompletedAt.timeIntervalSince1970.isFinite && committedAt.timeIntervalSince1970.isFinite
    }

    private struct Metadata: Codable {
        let schemaVersion: Int
        let tileGridRevision: Int
        let node: String
        let channel: Int
        let style: String
        let observedAtUnixSeconds: Int64
        let downloadCompletedAt: Date
        let committedAt: Date
        let width: Int
        let height: Int
        let pngByteCount: Int
        let pngSHA256: Data
    }
}
