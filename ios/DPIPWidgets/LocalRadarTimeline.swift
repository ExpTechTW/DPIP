import CoreLocation
import Foundation
import WidgetKit

enum RadarAvailability: String, Sendable {
    case fresh, stale, expired, empty, outside, incomplete, offline, invalid, capacity, location, needsAuthorization, revoked, preview, pending
}

struct LocalRadarEntry: TimelineEntry, Sendable {
    let date: Date
    let target: WidgetLocationTarget
    var place: String = ""
    var frame: LocalRadarFrame?
    var state: RadarAvailability
    var offline = false
    var effectiveDate: Date?
    // Render-only metadata. Neither affects the observation or its cache key.
    var gpsTownCode: String?
    var previewSize: RadarDimensions?

    var url: URL? {
        let value: String
        switch target {
        case .currentLocation: value = "current-location"
        case .saved(let code):
            guard WidgetResolvedWeatherLocationValidation.isValidRegionCode(code) else { return nil }
            value = "region%3A" + code
        case .invalid: return nil
        }
        return URL(string: "dpip:///map?layer=radar&widgetLocation=" + value)
    }

    static func plan(target: WidgetLocationTarget, place: String, frame: LocalRadarFrame?,
                     failure: RadarAvailability, time: WeatherImageryTime, locationExpiry: Date? = nil,
                     gpsTownCode: String? = nil) -> Timeline<Self> {
        let policy = RadarRefreshPolicy()
        let projection = WeatherImageryProjection(effective: time.effective, device: time.device)
        let next = projection.reload(nil, interval: policy.attemptInterval)
        var first = Self(date: time.device, target: target, place: place, state: failure)
        guard let frame, policy.accepts(frame.observation, at: time.effective) else {
            // A saved town can disappear between lookup and publication.
            // The recovery prompt must not announce the previously resolved name.
            if target == .currentLocation || failure == .invalid { first.place = "" }
            if let frame {
                first.state = frame.observation.observedAt > time.effective ? .incomplete : .expired
            }
            return Timeline(entries: [first], policy: .after(next))
        }
        first.frame = frame
        if target == .currentLocation, frame.viewport.source == .gps { first.gpsTownCode = gpsTownCode }
        first.effectiveDate = time.effective
        first.offline = failure == .offline
        let instant = frame.observation.observedAt
        let stale = instant.addingTimeInterval(policy.freshThreshold)
        let radarExpiry = projection.date(instant.addingTimeInterval(policy.hardExpiry))
        let expires = min(radarExpiry, locationExpiry ?? .distantFuture)
        if expires <= time.device {
            return Timeline(entries: [Self(date: time.device, target: target, state: .location)], policy: .after(next))
        }
        first.state = stale <= time.effective ? .stale : frame.hasVisibleEchoes ? .fresh : .empty
        var entries = [first]
        for change in RadarObservationTime.transitions(small: frame.viewport.family == .small, projection: projection,
                                                       stale: stale, expires: expires) {
            entries.append(Self(date: projection.date(change), target: target, place: place, frame: frame,
                                state: change < stale ? first.state : .stale, offline: first.offline,
                                effectiveDate: change, gpsTownCode: first.gpsTownCode))
        }
        entries.append(Self(date: expires, target: target, place: target == .currentLocation ? "" : place,
                            state: expires < radarExpiry ? .location : .expired))
        return Timeline(entries: entries, policy: .after(min(next, locationExpiry ?? .distantFuture)))
    }
}

struct RadarDimensions: Sendable {
    let family: LocalRadarViewport.Family
    let width, height: Int

    init?(family: WidgetFamily, size: CGSize) {
        guard size.width.isFinite, size.height.isFinite, min(size.width, size.height) > 1 else { return nil }
        switch family {
        case .systemSmall: self.family = .small
        case .systemMedium: self.family = .medium
        case .systemLarge: self.family = .large
        case .systemExtraLarge: self.family = .extraLarge
        default: return nil
        }
        let scale = min(2, 1300 / max(size.width, size.height))
        width = Int((size.width * scale).rounded())
        height = Int((size.height * scale).rounded())
    }
}

@available(iOS 17.0, *)
actor RadarLocationRequests {
    struct Reading: Sendable {
        let position: RadarPosition
        let town: WidgetTownship?
        let fix: RadarFix
        let expires: Date
    }
    private var active: (epoch: UUID, task: Task<Reading?, Never>, consumers: Int)?

    func read(_ owner: LocalRadarLease, runtime: LocalRadarRuntime, deadline: TimeInterval) async -> Reading? {
        if let current = active, current.epoch == owner.epoch {
            active?.consumers += 1
            return await current.task.value
        }
        let task = Task<Reading?, Never> {
            let clock = runtime.clock
            let permission = runtime.permission
            guard permission.permits(), let token = try? runtime.store.beginLocation(owner) else { return nil }
            let start = Date.now
            let remaining = min(4, deadline - clock.instant())
            guard remaining > 0 else { return nil }
            let client = await WidgetCurrentLocationClient(timeout: remaining, desiredAccuracy: kCLLocationAccuracyHundredMeters)
            guard case .acquired(let location) = await client.acquireLocation(), let sample = location.sample,
                  let geography = LocalRadarRuntime.geography,
                  let accuracy = sample.horizontalAccuracy,
                  let position = RadarPosition.qualify(sample, now: .now, started: start,
                                                       resolver: runtime.store.resolver, geography: geography),
                  let view = position.viewport(.medium, width: 676, height: 316) else { return nil }
            let precise = view.source == .gps
            let fix = RadarFix(token: token, source: LocalRadarSource(view)) {
                clock.instant() < deadline && permission.permits(precise: precise)
                    && (0...600).contains(Date.now.timeIntervalSince(sample.timestamp))
            }
            // Resolve once per shared fix, independently of the requested family.
            // Only the label and the overlay use this result. Keep the GPS crop.
            let town: WidgetTownship?
            switch position {
            case .township(let area): town = area
            case .gps(let point):
                town = RadarPosition.containingTown(point, accuracy: accuracy, resolver: runtime.store.resolver,
                                                     geography: geography)
            }
            return Reading(position: position, town: town, fix: fix, expires: sample.timestamp.addingTimeInterval(600))
        }
        active = (owner.epoch, task, 1)
        return await task.value
    }

    func release(_ owner: LocalRadarLease) {
        guard active?.epoch == owner.epoch else { return }
        active?.consumers -= 1
        if active?.consumers == 0 { active = nil }
    }
}

@available(iOS 17.0, *)
final class LocalRadarRuntime: Sendable {
    static let geography = try? LocalRadarGeography.load(bundle: .main)
    static let resolver = try? WidgetTownshipResourceLoader().load(bundle: .main)
    @MainActor static let shared: LocalRadarRuntime? = {
        guard let url = DPIPWidgetProviderRuntime.appGroupContainerURL, let resolver else { return nil }
        return LocalRadarRuntime(store: LocalRadarStore(containerURL: url, resolver: resolver))
    }()

    let store: LocalRadarStore
    let permission: RadarPermission
    let inventory: LocalRadarInventory
    let coordinator: LocalRadarRefreshCoordinator
    let locations = RadarLocationRequests()
    let clock = SatelliteRefreshClock(serverClock: .shared)

    @MainActor init(store: LocalRadarStore) {
        self.store = store
        permission = RadarPermission(store: store)
        inventory = LocalRadarInventory(store: store, permission: permission)
        coordinator = LocalRadarRefreshCoordinator(store: store, clock: clock) { [inventory] in
            _ = try await inventory.synchronize()
        }
    }

    func timeline(_ item: RadarInstallation, dimensions size: RadarDimensions,
                  owners: LocalRadarInventory.Owners, deadline: TimeInterval) async -> Timeline<LocalRadarEntry> {
        let target = WidgetLocationTarget(identifier: item.identifier)
        var name = ""
        func unavailable(_ state: RadarAvailability) async -> Timeline<LocalRadarEntry> {
            await LocalRadarEntry.plan(target: target, place: target == .currentLocation ? "" : name,
                                       frame: nil, failure: state, time: clock.timelineTime())
        }
        guard let id = item.identity() else { return await unavailable(.invalid) }
        if case let .saved(code) = target {
            let catalog = WidgetLocationCatalogStore(containerURL: store.containerURL).load()
            guard let town = store.resolve(.saved(regionCode: code), in: catalog)
            else { return await unavailable(.invalid) }
            name = town.administrativeAreaName + town.displayName
        } else if !permission.permits() {
            try? store.revokeCurrent()
            return await unavailable(permission.recoveryState)
        }
        guard owners.installed.contains(id) else { return await unavailable(.pending) }
        guard let lease = owners.leases[id] else { return await unavailable(.capacity) }
        guard !Task.isCancelled, clock.instant() < deadline else { return await unavailable(.pending) }
        var reading: RadarLocationRequests.Reading?
        if target == .currentLocation {
            reading = await locations.read(lease, runtime: self, deadline: deadline)
            guard let reading else {
                await locations.release(lease)
                if !permission.permits() {
                    try? store.revokeCurrent()
                    return await unavailable(permission.recoveryState)
                }
                return await unavailable(.location)
            }
            guard let viewport = reading.position.viewport(size.family, width: size.width, height: size.height),
                  viewport.supported else {
                await locations.release(lease)
                return await unavailable(.outside)
            }
            if let town = reading.town { name = town.administrativeAreaName + town.displayName }
        }
        let result = await coordinator.refresh(lease, family: size.family, width: size.width, height: size.height,
                                               position: reading?.position, fix: reading?.fix, operationDeadline: deadline)
        defer { if lease.isCurrent { Task { await locations.release(lease) } } }
        guard let active = try? await inventory.synchronize(), active.leases[id] == lease else {
            return await unavailable(lease.isCurrent && !permission.permits() ? permission.recoveryState : .invalid)
        }
        let time = await clock.timelineTime()
        guard store.authorized(lease, fix: reading?.fix) else {
            if lease.isCurrent && !permission.permits() {
                try? store.revokeCurrent()
                return await unavailable(permission.recoveryState)
            }
            return await unavailable(lease.isCurrent ? .location : .invalid)
        }
        let failure: RadarAvailability
        switch result.outcome {
        case .networkFailure, .transientNetworkFailure, .deadlineExceeded: failure = .offline
        default: failure = .incomplete
        }
        return LocalRadarEntry.plan(target: target, place: name, frame: result.frame, failure: result.expired ? .expired : failure,
                                    time: time, locationExpiry: reading?.expires, gpsTownCode: reading?.town?.regionCode)
    }
}

@available(iOS 17.0, *)
struct LocalRadarProvider: AppIntentTimelineProvider {
    typealias Intent = LocalRadarIntent
    typealias Entry = LocalRadarEntry

    func placeholder(in context: Context) -> Entry {
        Self.sample(family: context.family, size: context.displaySize)
    }

    // Placeholder and Gallery contain no user target, observation, link or
    // authorization. The view draws a synthetic overlay on the bundled map.
    static func sample(family: WidgetFamily, size: CGSize) -> Entry {
        Entry(date: .now, target: .invalid(identifier: ""), state: .preview,
              previewSize: RadarDimensions(family: family, size: size))
    }

    func snapshot(for configuration: Intent, in context: Context) async -> Entry {
        if context.isPreview { return placeholder(in: context) }
        return Entry(date: .now, target: WidgetLocationTarget(identifier: configuration.place ?? ""), state: .pending)
    }

    func timeline(for configuration: Intent, in context: Context) async -> Timeline<Entry> {
        let item = RadarInstallation(identifier: configuration.place ?? "", family: context.family.rawValue)
        let target = WidgetLocationTarget(identifier: item.identifier)
        let fallback = Timeline(entries: [Entry(date: .now, target: target, state: .pending)],
                                policy: .after(.now.addingTimeInterval(300)))
        guard !context.isPreview, let dimensions = RadarDimensions(family: context.family, size: context.displaySize),
              let runtime = await LocalRadarRuntime.shared else { return fallback }
        let deadline = runtime.clock.instant() + RadarRefreshPolicy().operationDuration
        return await WidgetPublicationAuthorization.run(
            budgetNanoseconds: WidgetPublicationAuthorization.weatherRefreshBudget, unavailable: fallback,
            wait: { try await WidgetPublicationAuthorization.waitForDeadline($0) }
        ) { authorization in
            // Only LocalRadarInventory consumes the system's complete snapshot.
            // This callback cannot supply an installation, target or permission.
            guard let owners = try? await runtime.inventory.synchronize(), authorization.isEligible
            else { return fallback }
            return await runtime.timeline(item, dimensions: dimensions, owners: owners, deadline: deadline)
        }
    }
}
