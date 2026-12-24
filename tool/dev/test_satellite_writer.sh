#!/usr/bin/env bash
# macOS process-level test for the satellite and radar App Group writer protocol.
source "$(dirname "${BASH_SOURCE[0]}")/_lib.sh"
cd "$(repo_root)"

if [[ $OSTYPE != darwin* ]]; then
  printf 'The satellite writer process test needs macOS and Xcode.\n' >&2
  exit 1
fi

tmp="$(mktemp -d "${TMPDIR:-/tmp}/dpip-satellite-writer.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

cat > "$tmp/WriterProcessTest.swift" <<'SWIFT'
import Darwin
import Foundation

// Compile the real hold ledger and retry state used by RadarObservationStore.
// The writer harness has no refresh loop or WidgetKit runtime. Keep the two
// clock interfaces local to this test executable, without supplying test time.
struct SatelliteRefreshClock: Sendable {
    let timelineTime: @Sendable () async -> WeatherImageryTime
    let instant: @Sendable () -> TimeInterval
    let sleep: @Sendable (TimeInterval) async throws -> Void
}

struct WidgetSystemMonotonicTimeSource {
    func bootSessionIdentifier() -> UUID? {
        preconditionFailure("The observation writer must not sample the refresh clock")
    }
}

@main
struct WriterProcessTest {
    typealias Publish = (() throws -> Void) throws -> Void

    struct Writer {
        let recover: () throws -> Void
        let save: (Int64, Publish) throws -> Bool
    }

    struct Snapshot: Equatable {
        let timestamp: Int64
        let png: Data
    }

    struct Cache {
        let namespace: String
        let latest: () throws -> Snapshot?
        let acquire: () throws -> Writer?
    }

    static let timestamp: Int64 = 1_796_638_800
    static let now = Date(timeIntervalSince1970: TimeInterval(timestamp + 600))

    static func cache(_ product: String, container: URL) -> Cache {
        if product == "radar" {
            let store = RadarObservationStore(containerURL: container)
            return Cache(namespace: "RadarWidget", latest: {
                try store.loadLatest().map { Snapshot(timestamp: $0.observation.observedAtUnixSeconds, png: $0.png) }
            }, acquire: {
                guard let writer = try store.tryAcquireWriter() else { return nil }
                return Writer(recover: writer.recoverAbandonedWrites, save: { timestamp, publish in
                    let marker = Data(base64Encoded: "R0lGODlhAQABAAAAACH5BAEAAAAALAAAAAABAAEAAAIBADs=")!
                    let observation = RadarObservation(observedAtUnixSeconds: timestamp, sourceNode: .tnn1)!
                    let tiles = try WeatherImageryGrid.coordinates.map {
                        try RadarTile(observation: observation, coordinate: $0, data: marker, mimeType: "image/gif")
                    }
                    let mosaic = try RadarMosaicComposer().compose(tiles)
                    return try writer.save(mosaic, downloadCompletedAt: now, committedAt: now, publish: publish)
                })
            })
        }
        precondition(product == "satellite")
        let store = SatelliteObservationStore(containerURL: container)
        return Cache(namespace: "SatelliteWidget", latest: {
            try store.loadLatest().map { Snapshot(timestamp: $0.observation.observedAtUnixSeconds, png: $0.png) }
        }, acquire: {
            guard let writer = try store.tryAcquireWriter() else { return nil }
            return Writer(recover: writer.recoverAbandonedWrites, save: { timestamp, publish in
                // Synthetic 256 px lossless WebP, matching the native seam fixture.
                let webp = Data(base64Encoded: "UklGRigAAABXRUJQVlA4TBwAAAAv/8A/EA8w//M//0egiAcIBJL9pccoov8Z/+c/")!
                let observation = SatelliteObservation(observedAtUnixSeconds: timestamp)!
                let mosaic = try SatelliteMosaicComposer().compose(SatelliteTileGrid.coordinates.map {
                    SatelliteTile(observation: observation, coordinate: $0, webp: webp)
                })
                try writer.prepareObservationWrite()
                return try writer.save(mosaic, downloadCompletedAt: now, committedAt: now, publish: publish)
            })
        })
    }

    static func main() throws {
        let arguments = CommandLine.arguments
        let container = URL(fileURLWithPath: arguments.last!, isDirectory: true)
        let product = arguments[1]
        let store = cache(product, container: container)
        if arguments.count == 4 {
            guard let writer = try store.acquire() else {
                preconditionFailure("Child could not acquire writer")
            }
            func waitWithWriter() {
                FileHandle.standardOutput.write(Data([1]))
                _ = FileHandle.standardInput.readData(ofLength: 1)
            }
            if arguments[2] == "write" {
                try writer.recover()
                _ = try writer.save(timestamp + 600, { rename in
                    waitWithWriter()
                    try rename()
                })
            } else {
                withExtendedLifetime(writer) { waitWithWriter() }
            }
            return
        }

        try seed(store)
        guard let good = try store.latest(), good.timestamp == timestamp else {
            preconditionFailure("Could not read the last-known-good observation")
        }
        let other = cache(product == "radar" ? "satellite" : "radar", container: container)
        let pending = container.appendingPathComponent("Library/Caches/\(store.namespace)/v1/observation.pending")
        let lockFile = container.appendingPathComponent("Library/Application Support/\(store.namespace)/v1/refresh.lock")
        var originalInode: UInt64?
        for terminate in [false, true] {
            let child = Process()
            child.executableURL = URL(fileURLWithPath: arguments[0])
            child.arguments = [product, terminate ? "write" : "hold", container.path]
            let input = Pipe()
            let ready = Pipe()
            child.standardInput = input
            child.standardOutput = ready
            try child.run()
            defer {
                if child.isRunning { kill(child.processIdentifier, SIGKILL) }
                child.waitUntilExit()
            }
            guard child.processIdentifier != getpid(),
                  try ready.fileHandleForReading.read(upToCount: 1) == Data([1]),
                  try store.acquire() == nil else {
                preconditionFailure("Parent acquired while a different process owned the lock")
            }

            guard try other.acquire() != nil else {
                preconditionFailure("Lock scope leaked to the other product")
            }
            if terminate {
                try assertLastGood(store, good: good)
                precondition(FileManager.default.fileExists(atPath: pending.path))
                precondition(kill(child.processIdentifier, SIGKILL) == 0)
            } else {
                try input.fileHandleForWriting.close()
            }
            child.waitUntilExit()
            precondition(child.terminationReason == (terminate ? .uncaughtSignal : .exit))
            precondition(child.terminationStatus == (terminate ? SIGKILL : 0))
            guard let writer = try store.acquire() else {
                preconditionFailure("Writer remained locked after child exit")
            }
            try withExtendedLifetime(writer) {
                let attributes = try FileManager.default.attributesOfItem(atPath: lockFile.path)
                let inode = (attributes[.systemFileNumber] as? NSNumber)?.uint64Value
                precondition(inode != nil)
                if let originalInode { precondition(originalInode == inode) }
                originalInode = inode
                if terminate {
                    precondition(FileManager.default.fileExists(atPath: pending.path))
                    try assertLastGood(store, good: good)
                    try writer.recover()
                    precondition(!FileManager.default.fileExists(atPath: pending.path))
                    guard try writer.save(timestamp + 600, { try $0() }),
                          try store.latest()?.timestamp == timestamp + 600 else {
                        preconditionFailure("Could not publish after abandoned write recovery")
                    }
                }
            }
        }
        print("\(store.namespace) writer: contention, independent lock, SIGKILL before rename, last-good preservation and recovery passed")
    }

    static func seed(_ store: Cache) throws {
        guard let writer = try store.acquire() else { preconditionFailure("Seed writer remained locked") }
        try writer.recover()
        guard try writer.save(timestamp, { try $0() }) else { preconditionFailure("Could not seed observation") }
    }

    static func assertLastGood(_ store: Cache, good: Snapshot) throws {
        let latest = try store.latest()
        precondition(latest == good)
    }
}
SWIFT

xcrun --sdk macosx swiftc -swift-version 6 -O \
  ios/DPIPWidgets/WeatherImageryTiles.swift \
  ios/DPIPWidgets/WeatherImageryImageCodec.swift \
  ios/DPIPWidgets/WeatherImageryObservationFiles.swift \
  ios/DPIPWidgets/RadarTileClient.swift \
  ios/DPIPWidgets/RadarEmptyTileGIF.swift \
  ios/DPIPWidgets/RadarMosaicComposer.swift \
  ios/DPIPWidgets/RadarPNG.swift \
  ios/DPIPWidgets/WeatherImageryRefreshSupport.swift \
  ios/DPIPWidgets/RadarServerHold.swift \
  ios/DPIPWidgets/RadarObservationStore.swift \
  ios/DPIPWidgets/SatelliteTileClient.swift \
  ios/DPIPWidgets/SatelliteMosaicComposer.swift \
  ios/DPIPWidgets/SatelliteObservationStore.swift \
  "$tmp/WriterProcessTest.swift" -o "$tmp/writer-test"
"$tmp/writer-test" satellite "$tmp/satellite-run"
"$tmp/writer-test" radar "$tmp/radar-run"
