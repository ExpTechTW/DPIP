#!/usr/bin/env bash
# macOS process-level test for the satellite App Group writer protocol.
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

@main
struct WriterProcessTest {
    static func mosaic(at timestamp: Int64) throws -> SatelliteMosaic {
        // Synthetic 256 px lossless WebP, matching the native seam fixture.
        let webp = Data(base64Encoded: "UklGRigAAABXRUJQVlA4TBwAAAAv/8A/EA8w//M//0egiAcIBJL9pccoov8Z/+c/")!
        let observation = SatelliteObservation(observedAtUnixSeconds: timestamp)!
        return try SatelliteMosaicComposer().compose(SatelliteTileGrid.coordinates.map {
            SatelliteTile(observation: observation, coordinate: $0, webp: webp)
        })
    }

    static func main() throws {
        let arguments = CommandLine.arguments
        let container = URL(fileURLWithPath: arguments.last!, isDirectory: true)
        let store = SatelliteObservationStore(containerURL: container)
        let timestamp: Int64 = 1_796_638_800
        let now = Date(timeIntervalSince1970: TimeInterval(timestamp + 600))
        if arguments.count == 3 {
            guard let writer = try store.tryAcquireWriter() else {
                preconditionFailure("Child could not acquire writer")
            }
            func waitWithWriter() {
                FileHandle.standardOutput.write(Data([1]))
                _ = FileHandle.standardInput.readData(ofLength: 1)
            }
            if arguments[1] == "write" {
                try writer.prepareObservationWrite()
                try writer.save(mosaic(at: timestamp + 600), downloadCompletedAt: now, committedAt: now, publish: { rename in
                    waitWithWriter()
                    try rename()
                })
            } else {
                withExtendedLifetime(writer) { waitWithWriter() }
            }
            return
        }

        let good = try mosaic(at: timestamp)
        guard try store.save(good, downloadCompletedAt: now, committedAt: now) else {
            preconditionFailure("Could not seed the last-known-good observation")
        }
        let pending = container.appendingPathComponent("Library/Caches/SatelliteWidget/v1/observation.pending")
        let lockFile = container.appendingPathComponent("Library/Application Support/SatelliteWidget/v1/refresh.lock")
        var originalInode: UInt64?
        for terminate in [false, true] {
            let child = Process()
            child.executableURL = URL(fileURLWithPath: arguments[0])
            child.arguments = [terminate ? "write" : "hold", container.path]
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
                  try store.tryAcquireWriter() == nil else {
                preconditionFailure("Parent acquired while a different process owned the lock")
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
            guard let writer = try store.tryAcquireWriter() else {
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
                    try writer.recoverAbandonedWrites()
                    precondition(!FileManager.default.fileExists(atPath: pending.path))
                    let recovered = try mosaic(at: timestamp + 600)
                    guard try writer.save(recovered, downloadCompletedAt: now, committedAt: now) else {
                        preconditionFailure("Could not publish after abandoned write recovery")
                    }
                    try assertLastGood(store, good: recovered)
                }
            }
        }
        print("Satellite writer: contention, SIGKILL before rename, last-good preservation and recovery passed")
    }

    static func assertLastGood(_ store: SatelliteObservationStore, good: SatelliteMosaic) throws {
        let latest = try store.loadLatest()
        precondition(latest?.observation == good.observation && latest?.png == good.png)
    }
}
SWIFT

xcrun --sdk macosx swiftc -swift-version 6 -O \
  ios/DPIPWidgets/SatelliteTileClient.swift \
  ios/DPIPWidgets/SatelliteMosaicComposer.swift \
  ios/DPIPWidgets/SatelliteObservationStore.swift \
  "$tmp/WriterProcessTest.swift" -o "$tmp/writer-test"
"$tmp/writer-test" "$tmp/container"
