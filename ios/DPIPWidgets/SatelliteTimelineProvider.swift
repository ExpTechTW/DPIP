import Foundation
import OSLog
import WidgetKit

struct SatelliteFrame: Sendable {
    let observation: SatelliteObservation
    let imagery: SatelliteImagery

    init(observation: SatelliteObservation, imagery: SatelliteImagery) {
        self.observation = observation
        self.imagery = imagery
    }

    init(_ record: SatelliteStoredObservation) {
        self.init(observation: record.observation, imagery: record.imagery)
    }
}

enum Freshness: String, Sendable {
    case fresh, stale, unavailable
}

struct SatelliteEntry: TimelineEntry, Sendable {
    let date: Date
    let frame: SatelliteFrame?
    let freshness: Freshness

    init(date: Date, frame: SatelliteFrame? = nil, freshness: Freshness = .unavailable) {
        self.date = date
        self.frame = freshness == .unavailable ? nil : frame
        self.freshness = self.frame == nil ? .unavailable : freshness
    }

#if DEBUG
    private(set) var isSyntheticPreview = false

    init(previewDate: Date, frame: SatelliteFrame? = nil, freshness: Freshness = .unavailable) {
        self.init(date: previewDate, frame: frame, freshness: freshness)
        isSyntheticPreview = true
    }
#endif
}

enum SatelliteTimelinePlanner {
    private static let staleAfter: TimeInterval = 30 * 60

    static func entry(
        observation: SatelliteStoredObservation?, effectiveNow: Date, deviceNow: Date,
        policy: SatelliteRefreshPolicy = .init()
    ) -> SatelliteEntry {
        guard let observation, policy.accepts(observation.observation, at: effectiveNow) else {
            return SatelliteEntry(date: deviceNow)
        }
        let age = effectiveNow.timeIntervalSince(observation.observation.observedAt)
        return SatelliteEntry(date: deviceNow, frame: SatelliteFrame(observation),
                              freshness: age < staleAfter ? .fresh : .stale)
    }

    static func timeline(
        observation: SatelliteStoredObservation?, effectiveNow: Date, deviceNow: Date,
        nextEligibleRefresh: Date?, policy: SatelliteRefreshPolicy = .init()
    ) -> Timeline<SatelliteEntry> {
        // Observation timestamps remain in the API's time domain. Only the
        // dates used for WidgetKit scheduling are projected to device time.
        let deviceOffset = deviceNow.timeIntervalSince(effectiveNow)
        let current = entry(observation: observation, effectiveNow: effectiveNow, deviceNow: deviceNow, policy: policy)
        var entries = [current]
        if let frame = current.frame {
            let observedAt = frame.observation.observedAt
            let staleAt = observedAt.addingTimeInterval(staleAfter + deviceOffset)
            let expiresAt = observedAt.addingTimeInterval(policy.hardExpiry + deviceOffset)
            if current.freshness == .fresh, staleAt > deviceNow, staleAt < expiresAt {
                entries.append(SatelliteEntry(date: staleAt, frame: frame, freshness: .stale))
            }
            if expiresAt > deviceNow {
                entries.append(SatelliteEntry(date: expiresAt))
            }
        }
        let reloadAt = nextEligibleRefresh.flatMap { $0 > effectiveNow ? $0 : nil }
            ?? effectiveNow.addingTimeInterval(policy.attemptInterval)
        // Keep the transitions even when requesting an earlier reload.
        // WidgetKit may deliver either a reload or a transition late.
        return Timeline(entries: entries, policy: .after(reloadAt.addingTimeInterval(deviceOffset)))
    }
}

struct SatelliteTimelineProvider: TimelineProvider {
    private static let log = Logger(subsystem: "com.exptech.dpip.satellite", category: "widget")
    private static let sharedCoordinator: SatelliteRefreshCoordinator = {
        let container = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: FileNativeLog.appGroupIdentifier
        )
        return SatelliteRefreshCoordinator(store: container.map(SatelliteObservationStore.init(containerURL:)))
    }()

    let coordinator: SatelliteRefreshCoordinator

    init(coordinator: SatelliteRefreshCoordinator = Self.sharedCoordinator) {
        self.coordinator = coordinator
    }

    func placeholder(in context: Context) -> SatelliteEntry {
        placeholder()
    }

    func placeholder() -> SatelliteEntry {
        SatelliteEntry(date: .now)
    }

    func getSnapshot(in context: Context, completion: @escaping (SatelliteEntry) -> Void) {
        getSnapshot(completion: completion)
    }

    @discardableResult
    func getSnapshot(completion: @escaping (SatelliteEntry) -> Void) -> Task<Void, Never> {
        Task {
            let time = await coordinator.timelineTime()
            let observation = await coordinator.cachedObservation(at: time.effective)
            completion(SatelliteTimelinePlanner.entry(
                observation: observation, effectiveNow: time.effective, deviceNow: time.device,
                policy: coordinator.policy
            ))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SatelliteEntry>) -> Void) {
        Self.log.info("Timeline requested for \(String(describing: context.family), privacy: .public)")
        getTimeline(completion: completion)
    }

    @discardableResult
    func getTimeline(completion: @escaping (Timeline<SatelliteEntry>) -> Void) -> Task<Void, Never> {
        Task {
            let result = await coordinator.refresh()
            // Calibration may have changed since refresh returned.
            let time = await coordinator.timelineSchedule()
            completion(SatelliteTimelinePlanner.timeline(
                observation: result.observation, effectiveNow: time.effective, deviceNow: time.device,
                nextEligibleRefresh: time.next, policy: coordinator.policy
            ))
        }
    }
}
