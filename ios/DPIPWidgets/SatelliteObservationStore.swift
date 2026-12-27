import CoreGraphics
import CryptoKit
import Darwin
import Foundation
import UniformTypeIdentifiers

struct SatelliteStoredObservation: Sendable {
    let observation: SatelliteObservation
    let downloadCompletedAt: Date
    let committedAt: Date
    let png: Data
    let imagery: SatelliteImagery
}

enum SatelliteObservationStoreError: Error, Equatable {
    case invalidDates
    case recordTooLarge
    case storageBudgetExceeded
    case invalidStorageItem
}

/// Slots are immutable once published. A reader can open the old or new
/// inode during a rename. Every writer holds the same App Group flock from
/// recovery and revalidation through publication.
struct SatelliteObservationStore: Sendable {
    static let maximumRecordBytes = 1024 * 1024
    static let maximumStorageBytes = 4 * 1024 * 1024

    private static let format = Data("DPSO".utf8)
    private static let schemaVersion = 1
    private static let maximumMetadataBytes = 4 * 1024
    private static let maximumAttemptStateBytes = 16 * 1024

    private let directory: URL
    private let coordinationDirectory: URL

    init(containerURL: URL) {
        directory = containerURL.appendingPathComponent("Library/Caches/SatelliteWidget/v1", isDirectory: true)
        // Keep the lock inode and throttle state out of the purgeable mosaic
        // cache. Never rename or unlink the lock file, even if it is unlocked.
        coordinationDirectory = containerURL.appendingPathComponent(
            "Library/Application Support/SatelliteWidget/v1", isDirectory: true
        )
    }

    func loadLatest(
        accepting: (SatelliteObservation) -> Bool = { _ in true }
    ) throws -> SatelliteStoredObservation? {
        let records = try slots.map { try readSlot($0) }
        return records.compactMap { $0 }.filter { accepting($0.observation) }.max {
            $0.observation.observedAtUnixSeconds < $1.observation.observedAtUnixSeconds
        }
    }

    func tryAcquireWriter() throws -> Writer? {
        try FileManager.default.createDirectory(at: coordinationDirectory, withIntermediateDirectories: true)
        let lock = coordinationDirectory.appendingPathComponent("refresh.lock")
        let descriptor = Darwin.open(lock.path, O_CREAT | O_RDWR | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK, 0o600)
        guard descriptor >= 0 else { throw Self.posixError() }
        var acquired = false
        defer {
            if !acquired { Darwin.close(descriptor) }
        }
        var info = stat()
        guard fstat(descriptor, &info) == 0 else { throw Self.posixError() }
        guard info.st_mode & S_IFMT == S_IFREG else { throw SatelliteObservationStoreError.invalidStorageItem }
        while flock(descriptor, LOCK_EX | LOCK_NB) != 0 {
            let error = Self.posixError()
            if error.code == .EWOULDBLOCK { return nil }
            if error.code != .EINTR { throw error }
            try Task.checkCancellation()
        }
        acquired = true
        return Writer(store: self, descriptor: descriptor)
    }

    // The writer publishes by rename, so a contending reader sees a complete
    // reservation or recovery decision without acquiring the writer lock.
    func loadAttemptState() throws -> Data? {
        guard let attributes = try attributes(at: attemptState) else { return nil }
        guard attributes[.type] as? FileAttributeType == .typeRegular else {
            throw SatelliteObservationStoreError.invalidStorageItem
        }
        let file = try FileHandle(forReadingFrom: attemptState)
        defer { try? file.close() }
        return try file.read(upToCount: Self.maximumAttemptStateBytes + 1)
    }

    private var attemptState: URL {
        coordinationDirectory.appendingPathComponent("refresh.json")
    }

    /// Scoped ownership of an open file description. Closing it also releases
    /// the lock on normal teardown. The kernel closes it on process exit.
    final class Writer {
        private let store: SatelliteObservationStore
        private let descriptor: Int32

        fileprivate init(store: SatelliteObservationStore, descriptor: Int32) {
            self.store = store
            self.descriptor = descriptor
        }

        deinit { Darwin.close(descriptor) }

        private var attemptPending: URL { store.coordinationDirectory.appendingPathComponent("refresh.pending") }
        private var observationPending: URL { store.directory.appendingPathComponent("observation.pending") }

        func recoverAbandonedWrites() throws {
            try store.removePending(at: observationPending)
            try store.removePending(at: attemptPending)
        }

        func prepareObservationWrite() throws {
            try FileManager.default.createDirectory(at: store.directory, withIntermediateDirectories: true)
            for slot in store.slots {
                if let attributes = try store.attributes(at: slot),
                   attributes[.type] as? FileAttributeType != .typeRegular {
                    throw SatelliteObservationStoreError.invalidStorageItem
                }
            }
            try Data().write(to: observationPending, options: .withoutOverwriting)
            try store.removePending(at: observationPending)
        }

        func writeAttemptState(_ data: Data) throws {
            guard data.count <= SatelliteObservationStore.maximumAttemptStateBytes else {
                throw SatelliteObservationStoreError.recordTooLarge
            }
            defer { try? store.removePending(at: attemptPending) }
            try data.write(to: attemptPending, options: .withoutOverwriting)
            try SatelliteObservationStore.rename(attemptPending, to: store.attemptState)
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
            let slots = store.slots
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

            // The pending file and both slots share the Phase 1.1 size cap.
            // An oversized slot can never be last-known-good.
            var remaining = SatelliteObservationStore.maximumStorageBytes - record.count
            for slot in slots {
                guard let attributes = try store.attributes(at: slot),
                      attributes[.type] as? FileAttributeType == .typeRegular,
                      let size = attributes[.size] as? NSNumber else { continue }
                if size.int64Value > Int64(SatelliteObservationStore.maximumRecordBytes) {
                    try FileManager.default.removeItem(at: slot)
                } else {
                    remaining -= size.intValue
                }
            }
            guard remaining >= 0 else { throw SatelliteObservationStoreError.storageBudgetExceeded }

            defer { try? store.removePending(at: observationPending) }
            try record.write(to: observationPending, options: .withoutOverwriting)
            try Task.checkCancellation()
            try publish {
                try SatelliteObservationStore.rename(observationPending, to: destination)
            }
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

    private static func posixError() -> POSIXError {
        POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
    }

    private static func rename(_ source: URL, to destination: URL) throws {
        // The other slot and any readers holding the replaced inode survive.
        guard Darwin.rename(source.path, destination.path) == 0 else { throw posixError() }
    }

    private func removePending(at url: URL) throws {
        guard let attributes = try attributes(at: url) else { return }
        guard attributes[.type] as? FileAttributeType == .typeRegular else {
            throw SatelliteObservationStoreError.invalidStorageItem
        }
        try FileManager.default.removeItem(at: url)
    }

    private var slots: [URL] {
        ["observation-a.record", "observation-b.record"].map { directory.appendingPathComponent($0) }
    }

    private func attributes(at url: URL) throws -> [FileAttributeKey: Any]? {
        do {
            return try FileManager.default.attributesOfItem(atPath: url.path)
        } catch let error as CocoaError where error.code == .fileNoSuchFile || error.code == .fileReadNoSuchFile {
            return nil
        }
    }

    private func readSlot(_ slot: URL) throws -> SatelliteStoredObservation? {
        guard let attributes = try attributes(at: slot),
              attributes[.type] as? FileAttributeType == .typeRegular,
              let size = attributes[.size] as? NSNumber,
              size.int64Value <= Int64(Self.maximumRecordBytes) else { return nil }
        do {
            let file = try FileHandle(forReadingFrom: slot)
            defer { try? file.close() }
            guard let bytes = try file.read(upToCount: Self.maximumRecordBytes + 1) else { return nil }
            return autoreleasepool { Self.decodeRecord(bytes) }
        } catch let error as CocoaError where error.code == .fileNoSuchFile || error.code == .fileReadNoSuchFile {
            return nil
        }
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
              let image = SatelliteMosaicComposer.decodeImage(png, type: .png, size: SatelliteTileGrid.size),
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
