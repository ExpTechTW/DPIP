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

/// WidgetKit schedules on the device clock. Compare observation days on
/// the calibrated clock, including entries WidgetKit renders in advance.
enum RadarObservationTime {
    static let calendar: Calendar = {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(identifier: "Asia/Taipei")!
        return value
    }()

    /// Only Small drops the date. Midnight can precede, follow or coincide
    /// with staleness. Never extend the lifetime of a location or a frame.
    static func transitions(small: Bool, projection: WeatherImageryProjection,
                            stale: Date, expires: Date) -> [Date] {
        var changes = [stale]
        if small, let day = calendar.dateInterval(of: .day, for: projection.effective), day.end != stale {
            changes.append(day.end)
        }
        return changes.filter { $0 > projection.effective && projection.date($0) < expires }.sorted()
    }
}

struct RadarEntry: TimelineEntry, Sendable {
    let date: Date
    let effectiveDate: Date
    let expired: Bool
    private(set) var frame: RadarFrame? = nil
    private(set) var freshness: Freshness = .unavailable

    init(date: Date, frame: RadarFrame? = nil, freshness: Freshness = .unavailable,
         effectiveDate: Date? = nil, expired: Bool = false) {
        self.date = date
        self.effectiveDate = effectiveDate ?? date
        self.expired = expired && frame == nil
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
            let expired = observation.map { effectiveNow.timeIntervalSince($0.observation.observedAt) >= policy.hardExpiry }
            return RadarEntry(date: deviceNow, expired: expired == true)
        }
        let age = effectiveNow.timeIntervalSince(observation.observation.observedAt)
        return RadarEntry(date: deviceNow, frame: RadarFrame(observation),
                          freshness: age < policy.freshThreshold ? .fresh : .stale, effectiveDate: effectiveNow)
    }

    static func timeline(
        observation: RadarStoredObservation?, effectiveNow: Date, deviceNow: Date,
        nextEligibleRefresh: Date?, policy: RadarRefreshPolicy, small: Bool = false
    ) -> Timeline<RadarEntry> {
        let projection = WeatherImageryProjection(effective: effectiveNow, device: deviceNow)
        let current = entry(observation: observation, effectiveNow: effectiveNow, deviceNow: deviceNow, policy: policy)
        var entries = [current]
        if let frame = current.frame {
            let observedAt = frame.observation.observedAt
            let stale = observedAt.addingTimeInterval(policy.freshThreshold)
            let expires = projection.date(observedAt.addingTimeInterval(policy.hardExpiry))
            for change in RadarObservationTime.transitions(small: small, projection: projection,
                                                           stale: stale, expires: expires) {
                entries.append(RadarEntry(date: projection.date(change), frame: frame,
                                          freshness: change < stale ? .fresh : .stale, effectiveDate: change))
            }
            if expires > deviceNow { entries.append(RadarEntry(date: expires, expired: true)) }
        }

        let next = projection.reload(nextEligibleRefresh, interval: policy.attemptInterval)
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
        getTimeline(small: context.family == .systemSmall, completion: completion)
    }

    @discardableResult
    func getTimeline(small: Bool = false, completion: @escaping (Timeline<RadarEntry>) -> Void) -> Task<Void, Never> {
        Task {
            let result = await coordinator.refresh()
            let time = await coordinator.timelineSchedule()
            var observation = result.observation
            if coordinator.policy.needsReselection(observation, among: result.slots, at: time.effective) {
                observation = await coordinator.cachedObservation(at: time.effective)
            }
            completion(RadarTimelinePlanner.timeline(
                observation: observation, effectiveNow: time.effective, deviceNow: time.device,
                nextEligibleRefresh: time.next, policy: coordinator.policy, small: small
            ))
        }
    }
}
