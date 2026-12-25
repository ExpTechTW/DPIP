import Darwin
import Foundation

enum WeatherImageryObservationStoreError: Error, Equatable {
    case invalidDates
    case recordTooLarge
    case storageBudgetExceeded
    case invalidStorageItem
}

/// The inode stays in Application Support so cache eviction cannot split
/// existing and future writers onto different locks.
final class WeatherImageryWriterLock {
    private let descriptor: Int32

    fileprivate init(descriptor: Int32) {
        self.descriptor = descriptor
    }

    deinit { Darwin.close(descriptor) }
}

/// Files shared by both two-slot observation caches. The product store
/// selects the replacement slot while it holds its writer lock.
struct WeatherImageryObservationFiles: Sendable {
    static let maximumRecordBytes = 1024 * 1024
    static let maximumStorageBytes = 4 * 1024 * 1024
    static let maximumMetadataBytes = 4 * 1024

    private let directory: URL
    let coordinationDirectory: URL

    init(containerURL: URL, namespace: String) {
        directory = containerURL.appendingPathComponent("Library/Caches/\(namespace)/v1", isDirectory: true)
        coordinationDirectory = containerURL.appendingPathComponent(
            "Library/Application Support/\(namespace)/v1", isDirectory: true
        )
    }

    // Short, synchronous metadata transactions only. Never wait here for
    // a download or for a per-observation writer to become available.
    func transaction<T>(_ body: () throws -> T) throws -> T {
        for _ in 0..<100 {
            if let lock = try tryAcquireWriter() {
                return try withExtendedLifetime(lock, body)
            }
            usleep(1_000)
        }
        throw POSIXError(.EWOULDBLOCK)
    }

    func replaceState(_ data: Data, named name: String, limit: Int = 4096) throws {
        guard data.count <= limit else { throw WeatherImageryObservationStoreError.recordTooLarge }
        let url = coordinationDirectory.appendingPathComponent(name)
        let temporary = url.appendingPathExtension("pending")
        try removePending(at: temporary)
        defer { try? removePending(at: temporary) }
        try data.write(to: temporary, options: .withoutOverwriting)
        try Self.rename(temporary, to: url)
    }

    private var pending: URL { directory.appendingPathComponent("observation.pending") }

    func tryAcquireWriter(named name: String = "refresh.lock") throws -> WeatherImageryWriterLock? {
        try FileManager.default.createDirectory(at: coordinationDirectory, withIntermediateDirectories: true)
        let lock = coordinationDirectory.appendingPathComponent(name)
        let descriptor = Darwin.open(lock.path, O_CREAT | O_RDWR | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK, 0o600)
        guard descriptor >= 0 else { throw Self.posixError() }
        var acquired = false
        defer {
            if !acquired { Darwin.close(descriptor) }
        }
        var info = stat()
        guard fstat(descriptor, &info) == 0 else { throw Self.posixError() }
        guard info.st_mode & S_IFMT == S_IFREG else { throw WeatherImageryObservationStoreError.invalidStorageItem }
        while flock(descriptor, LOCK_EX | LOCK_NB) != 0 {
            let error = Self.posixError()
            if error.code == .EWOULDBLOCK { return nil }
            if error.code != .EINTR { throw error }
            try Task.checkCancellation()
        }
        acquired = true
        return WeatherImageryWriterLock(descriptor: descriptor)
    }

    func recoverAbandonedObservation() throws {
        try removePending(at: pending)
    }

    func prepareDirectory() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for slot in slots {
            if let attributes = try attributes(at: slot),
               attributes[.type] as? FileAttributeType != .typeRegular {
                throw WeatherImageryObservationStoreError.invalidStorageItem
            }
        }
    }

    func prepareObservationWrite() throws {
        try prepareDirectory()
        try Data().write(to: pending, options: .withoutOverwriting)
        try removePending(at: pending)
    }

    func publish(_ record: Data, to destination: URL, privateLocation: Bool = false, publish: (() throws -> Void) throws -> Void) throws {
        guard record.count <= Self.maximumRecordBytes else { throw WeatherImageryObservationStoreError.recordTooLarge }
        // The pending file and both slots share the product size cap.
        // An oversized slot can never be last-known-good.
        var remaining = Self.maximumStorageBytes - record.count
        for slot in slots {
            guard let attributes = try attributes(at: slot),
                  attributes[.type] as? FileAttributeType == .typeRegular,
                  let size = attributes[.size] as? NSNumber else { continue }
            if size.int64Value > Int64(Self.maximumRecordBytes) {
                try FileManager.default.removeItem(at: slot)
            } else {
                remaining -= size.intValue
            }
        }
        guard remaining >= 0 else { throw WeatherImageryObservationStoreError.storageBudgetExceeded }

        defer { try? removePending(at: pending) }
        var options: Data.WritingOptions = .withoutOverwriting
        #if os(iOS)
        if privateLocation { options.insert(.completeFileProtection) }
        #endif
        try record.write(to: pending, options: options)
        try Task.checkCancellation()
        try publish {
            try Self.rename(pending, to: destination)
        }
    }

    private static func posixError() -> POSIXError {
        POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
    }

    static func rename(_ source: URL, to destination: URL) throws {
        // The other slot and any readers holding the replaced inode survive.
        guard Darwin.rename(source.path, destination.path) == 0 else { throw posixError() }
    }

    func removePending(at url: URL) throws {
        guard let attributes = try attributes(at: url) else { return }
        guard attributes[.type] as? FileAttributeType == .typeRegular else {
            throw WeatherImageryObservationStoreError.invalidStorageItem
        }
        try FileManager.default.removeItem(at: url)
    }

    var slots: [URL] {
        ["observation-a.record", "observation-b.record"].map { directory.appendingPathComponent($0) }
    }

    func attributes(at url: URL) throws -> [FileAttributeKey: Any]? {
        do {
            return try FileManager.default.attributesOfItem(atPath: url.path)
        } catch let error as CocoaError where error.code == .fileNoSuchFile || error.code == .fileReadNoSuchFile {
            return nil
        }
    }

    func readRecord(at slot: URL, maximumBytes: Int = Self.maximumRecordBytes) throws -> Data? {
        // Check the opened inode. A concurrent publisher can replace the
        // pathname, but the bytes behind this descriptor stay immutable.
        let descriptor = Darwin.open(slot.path, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK)
        guard descriptor >= 0 else {
            let error = Self.posixError()
            if error.code == .ENOENT || error.code == .ELOOP { return nil }
            throw error
        }
        let file = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        defer { try? file.close() }
        var info = stat()
        guard fstat(descriptor, &info) == 0 else { throw Self.posixError() }
        guard info.st_mode & S_IFMT == S_IFREG, info.st_size <= maximumBytes else { return nil }
        return try file.read(upToCount: maximumBytes + 1)
    }
}
