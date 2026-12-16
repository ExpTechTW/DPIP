import Foundation
import WidgetKit

struct RadarFrame: Sendable {
    let observation: RadarObservation
    let imagery: RadarImagery

    init(_ record: RadarStoredObservation) {
        observation = record.observation
        imagery = record.imagery
    }
}

struct RadarEntry: TimelineEntry, Sendable {
    let date: Date
    private(set) var frame: RadarFrame? = nil
    private(set) var freshness: Freshness = .unavailable

    init(date: Date, frame: RadarFrame? = nil, freshness: Freshness = .unavailable) {
        self.date = date
        self.frame = freshness == .unavailable ? nil : frame
        self.freshness = self.frame == nil ? .unavailable : freshness
    }

#if DEBUG
    private(set) var isSyntheticPreview = false

    init(previewDate: Date, frame: RadarFrame?, freshness: Freshness) {
        self.init(date: previewDate, frame: frame, freshness: freshness)
        isSyntheticPreview = true
    }
#endif
}

enum RadarTimelinePlanner {
    static func entry(
        observation: RadarStoredObservation?, effectiveNow: Date, deviceNow: Date, policy: RadarRefreshPolicy
    ) -> RadarEntry {
        guard let observation, policy.accepts(observation.observation, at: effectiveNow) else {
            return RadarEntry(date: deviceNow)
        }
        let age = effectiveNow.timeIntervalSince(observation.observation.observedAt)
        return RadarEntry(date: deviceNow, frame: RadarFrame(observation),
                          freshness: age < policy.freshThreshold ? .fresh : .stale)
    }

    static func timeline(
        observation: RadarStoredObservation?, effectiveNow: Date, deviceNow: Date,
        nextEligibleRefresh: Date?, policy: RadarRefreshPolicy
    ) -> Timeline<RadarEntry> {
        func projected(_ date: Date) -> Date {
            deviceNow.addingTimeInterval(date.timeIntervalSince(effectiveNow))
        }
        let current = entry(observation: observation, effectiveNow: effectiveNow, deviceNow: deviceNow, policy: policy)
        var entries = [current]
        if let frame = current.frame {
            let observedAt = frame.observation.observedAt
            let staleAt = projected(observedAt.addingTimeInterval(policy.freshThreshold))
            let expiresAt = projected(observedAt.addingTimeInterval(policy.hardExpiry))
            if current.freshness == .fresh, staleAt > deviceNow, staleAt < expiresAt {
                entries.append(RadarEntry(date: staleAt, frame: frame, freshness: .stale))
            }
            if expiresAt > deviceNow { entries.append(RadarEntry(date: expiresAt)) }
        }

        let next = nextEligibleRefresh.flatMap { $0 > effectiveNow ? projected($0) : nil }
            ?? deviceNow.addingTimeInterval(policy.attemptInterval)
        return Timeline(entries: entries, policy: .after(next))
    }
}

struct RadarTimelineProvider: TimelineProvider {
    private static let sharedCoordinator: RadarRefreshCoordinator = {
        let container = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: FileNativeLog.appGroupIdentifier
        )
        return RadarRefreshCoordinator(store: container.map(RadarObservationStore.init(containerURL:)))
    }()

    let coordinator: RadarRefreshCoordinator

    init(coordinator: RadarRefreshCoordinator = Self.sharedCoordinator) {
        self.coordinator = coordinator
    }

    func placeholder(in context: Context) -> RadarEntry { placeholder() }

    func placeholder() -> RadarEntry { RadarEntry(date: .now) }

    func getSnapshot(in context: Context, completion: @escaping (RadarEntry) -> Void) {
        getSnapshot(completion: completion)
    }

    @discardableResult
    func getSnapshot(completion: @escaping (RadarEntry) -> Void) -> Task<Void, Never> {
        Task {
            let time = await coordinator.timelineTime()
            let observation = await coordinator.cachedObservation(at: time.effective)
            completion(RadarTimelinePlanner.entry(
                observation: observation, effectiveNow: time.effective, deviceNow: time.device, policy: coordinator.policy
            ))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<RadarEntry>) -> Void) {
        getTimeline(completion: completion)
    }

    @discardableResult
    func getTimeline(completion: @escaping (Timeline<RadarEntry>) -> Void) -> Task<Void, Never> {
        Task {
            let result = await coordinator.refresh()
            let time = await coordinator.timelineTime()
            let next = await coordinator.nextEligibleRefresh(at: time.effective)
            completion(RadarTimelinePlanner.timeline(
                observation: result.observation, effectiveNow: time.effective, deviceNow: time.device,
                nextEligibleRefresh: next, policy: coordinator.policy
            ))
        }
    }
}
