import Foundation
import WidgetKit

enum ForecastWidgetFamilyPolicy {
    static func supportsForecast(_ family: WidgetFamily) -> Bool {
        switch family {
        case .systemMedium, .systemLarge:
            return true
        default:
            return false
        }
    }

    /// - Parameter calibratedDate: a calibrated instant, never a WidgetKit
    ///   entry date. Point labels are Taipei wall-clock readings of calibrated
    ///   time, so a device-clock date shifts the selection by the offset.
    /// - Parameter observationTime: Current Weather's Unix seconds, already in
    ///   the calibrated domain. Forecast publication is never a selector.
    static func visiblePoints(
        in forecast: ForecastWidgetSnapshot,
        at calibratedDate: Date,
        observationTime: Int?,
        family: WidgetFamily
    ) -> [ForecastWidgetPoint] {
        guard supportsForecast(family) else { return [] }
        return ForecastWidgetSelection.upcomingPoints(
            forecast.points, at: calibratedDate,
            observationTime: observationTime, limit: 5
        )
    }
}

#if DEBUG

enum WidgetWeatherRefreshDiagnostics {
    /// The widget process exits before the in-app log is opened. This buffer
    /// is what that launch imports.
    static func log(_ message: String) {
        // This file is also compiled into the test host. Skip the app-group
        // write there; a real widget refresh does not carry that environment.
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
            return
        }
        FileNativeLog.appGroup()?.record(
            level: .debug,
            tag: "WidgetWeatherRefresh",
            message: message
        )
    }

    static func targetIdentifier(_ target: WidgetLocationTarget) -> String {
        switch target {
        case .currentLocation:
            return "current-location"
        case .saved(let regionCode):
            return "region:\(regionCode)"
        case .invalid:
            return "invalid"
        }
    }

    static func snapshotSummary(
        _ snapshot: CurrentWeatherWidgetSnapshot?
    ) -> String {
        guard let snapshot else {
            return "unavailable"
        }

        return "sourceIdentifier=\(snapshot.sourceIdentifier ?? "none") "
            + "regionCode=\(snapshot.regionCode) "
            + "observationTime=\(snapshot.observationTime)"
    }
}
#endif

private extension CurrentWeatherWidgetSnapshot {
    func displayable(using sample: WidgetClockSample) -> Self? {
        guard observationTime > 0,
              Double(observationTime) <= sample.effective.timeIntervalSince1970 + ForecastWidgetExpiry.maximumFutureSkew
        else { return nil }
        return projected(using: sample)
    }
}

struct DPIPWidgetTimelinePlan: Sendable {
    let snapshot: CurrentWeatherWidgetSnapshot?
    let forecast: ForecastWidgetSnapshot?
    let states: [CurrentWeatherWidgetTimelineState]
    let reloadDate: Date
    var refresh: WeatherWidgetRefreshReport? = nil

    func forecast(at date: Date) -> ForecastWidgetSnapshot? {
        guard let forecast, let snapshot,
              ForecastWidgetExpiry.isUsable(
                  forecast,
                  at: date,
                  calibratedTimeOffsetMilliseconds:
                      snapshot.calibratedTimeOffsetMilliseconds
              ) else {
            return nil
        }
        return forecast
    }
}

struct DPIPWidgetTimelinePlanner: Sendable {
    typealias LoadSnapshot = @Sendable (
        WidgetLocationTarget
    ) -> CurrentWeatherWidgetSnapshot?
    typealias RefreshSaved = @Sendable (
        WidgetLocationTarget
    ) async -> CurrentWeatherWidgetRefreshResult
    typealias RefreshCurrent = @Sendable () async
        -> CurrentWeatherWidgetRefreshResult
    typealias LoadForecast = @Sendable (
        WidgetLocationTarget, String, Date
    ) -> ForecastWidgetSnapshot?
    typealias RefreshForecast = @Sendable (
        WidgetLocationTarget, String
    ) async -> Void
    typealias Now = @Sendable () -> Date

    private let coordinator: WeatherWidgetRefreshCoordinator?
    private let staleAfter: TimeInterval
    private let refreshInterval: TimeInterval
    private let loadForecast: LoadForecast
    private let now: Now
    private let refresh: @Sendable (WidgetLocationTarget, Bool) async
        -> (CurrentWeatherWidgetSnapshot?, WeatherWidgetRefreshReport?)

    init(
        staleAfter: TimeInterval,
        refreshInterval: TimeInterval,
        loadSnapshot: @escaping LoadSnapshot,
        loadForecast: @escaping LoadForecast,
        now: @escaping Now,
        coordinator: WeatherWidgetRefreshCoordinator?
    ) {
        self.coordinator = coordinator
        self.staleAfter = staleAfter
        self.refreshInterval = refreshInterval
        self.loadForecast = loadForecast
        self.now = now
        refresh = { target, wantsForecast in
            var report = await coordinator?.refresh(target: target, wantsForecast: wantsForecast)
            report?.readIdentity = coordinator?.identity(for: target)
            return (loadSnapshot(target), report)
        }
    }

    #if DEBUG
    // Retain the existing injected providers for the pre-coordinator timeline
    // and storage regression tests. WidgetKit uses the initializer above.
    init(
        staleAfter: TimeInterval,
        refreshInterval: TimeInterval,
        loadSnapshot: @escaping LoadSnapshot,
        refreshSaved: @escaping RefreshSaved,
        refreshCurrent: @escaping RefreshCurrent,
        loadForecast: @escaping LoadForecast = { _, _, _ in nil },
        refreshForecast: @escaping RefreshForecast = { _, _ in },
        now: @escaping Now
    ) {
        coordinator = nil
        self.staleAfter = staleAfter
        self.refreshInterval = refreshInterval
        self.loadForecast = loadForecast
        self.now = now
        refresh = { target, wantsForecast in
            // Match the DEBUG baseline's cache lookup before a refresh.
            if target.sourceIdentifier != nil { _ = loadSnapshot(target) }
            switch target {
            case .saved: _ = await refreshSaved(target)
            case .currentLocation: _ = await refreshCurrent()
            case .invalid: break
            }

            var snapshot = loadSnapshot(target)
            if wantsForecast, let current = snapshot, target.matches(snapshot: current) {
                await refreshForecast(target, current.regionCode)
                snapshot = loadSnapshot(target)
            }
            return (snapshot, nil)
        }
    }
    #endif

    func plan(
        for target: WidgetLocationTarget,
        family: WidgetFamily = .systemSmall
    ) async -> DPIPWidgetTimelinePlan {
        let demand = ForecastWidgetFamilyPolicy.supportsForecast(family)
        let (cached, result) = await refresh(target, demand)
        let observation = cached.flatMap { target.matches(snapshot: $0) ? $0 : nil }
        // The production loader returns a candidate without interpreting a
        // serialized offset. Only the post-read sample determines validity.
        let readDate = result?.clock.device ?? now()
        let candidate = demand ? observation.flatMap { loadForecast(target, $0.regionCode, readDate) } : nil
        let report: WeatherWidgetRefreshReport?
        if let coordinator, let result {
            report = await coordinator.revalidated(result, target: target, observation: observation, forecast: candidate)
        } else {
            report = nil
        }
        let snapshot = observation.flatMap { current -> CurrentWeatherWidgetSnapshot? in
            guard let report else { return current }
            guard !report.targetRemoved else { return nil }
            return current.displayable(using: report.clock)
        }
        return timeline(snapshot: snapshot, candidate: report?.forecastRemoved == true ? nil : candidate, family: family,
                        deviceNow: report?.clock.device ?? readDate, report: report)
    }

    /// Pure scheduling. An earlier reload request does not truncate the
    /// presentation fallback if the system defers or coalesces that request.
    private func timeline(
        snapshot: CurrentWeatherWidgetSnapshot?, candidate: ForecastWidgetSnapshot?,
        family: WidgetFamily, deviceNow: Date, report: WeatherWidgetRefreshReport?
    ) -> DPIPWidgetTimelinePlan {
        let horizon = deviceNow.addingTimeInterval(86_400)
        var states = CurrentWeatherWidgetTimeline.states(
            snapshot: snapshot, deviceNow: deviceNow, staleAfter: staleAfter
        ).filter { $0.date <= horizon }
        var reloadDate = deviceNow.addingTimeInterval(refreshInterval)
        var forecast: ForecastWidgetSnapshot?
        if let snapshot, let candidate, candidate.sourceIdentifier == snapshot.sourceIdentifier,
           candidate.regionCode == snapshot.regionCode, ForecastWidgetExpiry.isUsable(
                candidate, at: deviceNow, calibratedTimeOffsetMilliseconds: snapshot.calibratedTimeOffsetMilliseconds
           ) {
            forecast = candidate
            let offset = snapshot.calibratedTimeOffsetMilliseconds
            let expiry = ForecastWidgetExpiry.date(for: candidate, calibratedTimeOffsetMilliseconds: offset)
            let stale = ForecastWidgetExpiry.staleDate(for: candidate, calibratedTimeOffsetMilliseconds: offset)
            let calibration = CurrentWeatherWidgetTimeCalibration(snapshot: snapshot)
            var dates = Set(states.map(\.date))
            if stale > deviceNow { dates.insert(stale) }
            dates.insert(expiry)

            // The selector can stay pinned to the observation across an
            // hour. Compare the actual columns, including at observation
            // staleness, rather than assuming each hour changes the view.
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(identifier: "Asia/Taipei")!
            let effective = calibration.calibratedDate(fromDeviceDate: deviceNow)
            if var hour = calendar.dateInterval(of: .hour, for: effective)?.end {
                // 120 minutes plus two minutes of tolerated clock skew can
                // intersect at most three whole-hour boundaries.
                for _ in 0..<3 {
                    let date = calibration.deviceDate(forCalibratedDate: hour)
                    guard date < expiry else { break }
                    if date > deviceNow, !dates.contains(date) {
                        func columns(at instant: Date) -> [ForecastWidgetPoint] {
                            ForecastWidgetFamilyPolicy.visiblePoints(
                                in: candidate, at: instant, observationTime: snapshot.observationTime, family: family
                            )
                        }
                        if columns(at: hour.addingTimeInterval(-1)) != columns(at: hour) {
                            dates.insert(date)
                        }
                    }
                    hour = hour.addingTimeInterval(3_600)
                }
            }
            states = dates.sorted().map {
                CurrentWeatherWidgetTimeline.state(snapshot: snapshot, at: $0, staleAfter: staleAfter)
            }
            if report == nil {
                reloadDate = ForecastWidgetExpiry.requestedReloadDate(
                    now: deviceNow, normalReloadDate: reloadDate, expiry: expiry
                )
            }
        }
        if let report {
            reloadDate = Self.reloadDate(for: report, interval: refreshInterval)
        }
        #if DEBUG
        WidgetWeatherRefreshDiagnostics.log("cacheAfter " + WidgetWeatherRefreshDiagnostics.snapshotSummary(snapshot))
        WidgetWeatherRefreshDiagnostics.log(
            "timeline entries=\(states.count) stale=\(states.first?.isStale ?? false) "
                + "reloadDateUnix=\(reloadDate.timeIntervalSince1970)"
        )
        #endif
        return DPIPWidgetTimelinePlan(snapshot: snapshot, forecast: forecast, states: states,
                                      reloadDate: reloadDate, refresh: report)
    }

    static func recoveryFloor(interval: TimeInterval) -> TimeInterval {
        min(300, interval)
    }

    static func reloadDate(for report: WeatherWidgetRefreshReport, interval: TimeInterval) -> Date {
        let now = report.clock.device
        let floor = recoveryFloor(interval: interval)
        func delay(_ product: WeatherWidgetProductRefresh) -> TimeInterval {
            if let date = product.nextEligible {
                let seconds = date.timeIntervalSince(now)
                if seconds.isFinite, seconds > 0 {
                    // Recheck long server holds periodically without admitting
                    // another transfer. The durable receipt remains authoritative.
                    return max(floor, min(3_600, seconds))
                }
            }
            switch product.outcome {
            case .busy, .cancelled, .unavailable, .superseded, .cacheReused: return floor
            default: return interval
            }
        }
        var seconds = delay(report.observation)
        if report.forecast.eligibility != .notRequested {
            seconds = min(seconds, delay(report.forecast))
        }
        return now.addingTimeInterval(seconds)
    }
}

/// In-memory presentation only; never passed to a cache writer or planner.
struct DPIPWidgetSnapshotContent: Sendable {
    let snapshot: CurrentWeatherWidgetSnapshot?
    let forecast: ForecastWidgetSnapshot?
}

enum DPIPWidgetGalleryPreview {
    /// Use a complete sample, rather than attaching invented forecast values
    /// to a real observation. Also used by Canvas and WidgetKit placeholders.
    static func sample(at date: Date) -> DPIPWidgetSnapshotContent {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Taipei")!
        let hour = calendar.component(.hour, from: date)
        let isNight = hour < 6 || hour >= 18
        let transition = calendar.nextDate(
            after: date,
            matching: DateComponents(hour: isNight ? 6 : 18, minute: 0),
            matchingPolicy: .nextTime
        )!
        let nextHour = calendar.dateInterval(of: .hour, for: date)!.end
        let conditions: [(String, Int, Double, Int)] = [
            ("晴", 100, 28, 0),
            ("多雲", 200, 28, 10),
            ("多雲", 200, 27, 20),
            ("多雲有雨", 206, 27, 60),
            ("多雲有雨", 206, 26, 60),
        ]
        let points = conditions.enumerated().map { index, value in
            let pointDate = nextHour.addingTimeInterval(Double(index) * 3_600)
            let pointHour = calendar.component(.hour, from: pointDate)
            return ForecastWidgetPoint(
                time: String(format: "%02d:00", pointHour),
                temperature: value.2,
                weather: value.0,
                weatherCode: value.1,
                pop: value.3
            )!
        }
        let milliseconds = Int64(date.timeIntervalSince1970 * 1_000)
        return DPIPWidgetSnapshotContent(
            snapshot: CurrentWeatherWidgetSnapshot(
                schemaVersion: 7,
                sourceIdentifier: "region:407",
                regionCode: "407",
                regionName: String(localized: "widget.preview_location"),
                observationTime: Int(date.timeIntervalSince1970),
                stationName: "西屯",
                weather: "晴",
                weatherCode: 100,
                condition: .clear,
                isNight: isNight,
                nextDayNightTransitionTime: Int(transition.timeIntervalSince1970),
                calibratedTimeOffsetMilliseconds: 0,
                temperature: 28,
                humidity: 76,
                rain: 0,
                windDirection: "北北西",
                windSpeed: 1.3,
                apparentTemperature: 30
            ),
            forecast: ForecastWidgetSnapshot(
                sourceIdentifier: "region:407",
                regionCode: "407",
                updateTime: milliseconds,
                receivedAt: milliseconds,
                points: points
            )
        )
    }
}

struct DPIPWidgetProviderDependencies: Sendable {
    typealias LoadSnapshot = DPIPWidgetTimelinePlanner.LoadSnapshot
    typealias LoadForecast = DPIPWidgetTimelinePlanner.LoadForecast

    let loadSnapshot: LoadSnapshot
    let timelinePlanner: DPIPWidgetTimelinePlanner
    let loadForecast: LoadForecast

    init(loadSnapshot: @escaping LoadSnapshot,
         timelinePlanner: DPIPWidgetTimelinePlanner,
         loadForecast: @escaping LoadForecast = { _, _, _ in nil }) {
        self.loadSnapshot = loadSnapshot
        self.timelinePlanner = timelinePlanner
        self.loadForecast = loadForecast
    }

    func snapshot(
        for target: WidgetLocationTarget
    ) -> CurrentWeatherWidgetSnapshot? {
        loadSnapshot(target)
    }

    /// WidgetKit snapshots remain cache-only. The gallery fallback is selected
    /// here, outside getTimeline's planner and all persistence dependencies.
    func snapshotContent(
        for target: WidgetLocationTarget,
        at date: Date,
        family: WidgetFamily,
        isPreview: Bool, sample: WidgetClockSample? = nil
    ) -> DPIPWidgetSnapshotContent {
        let current = snapshot(for: target).flatMap { value -> CurrentWeatherWidgetSnapshot? in
            guard let sample else { return value }
            return value.displayable(using: sample)
        }
        let forecast = forecastSnapshot(
            for: target, currentSnapshot: current, at: date, family: family
        ).flatMap { value -> ForecastWidgetSnapshot? in
            guard let sample else { return value }
            guard value.sourceIdentifier == target.sourceIdentifier, value.regionCode == current?.regionCode,
                  ForecastWidgetExpiry.isUsable(value, at: sample.effective) else { return nil }
            return value
        }
        let cached = DPIPWidgetSnapshotContent(snapshot: current, forecast: forecast)
        guard isPreview, target.sourceIdentifier != nil else { return cached }

        // Small has no forecast: only the current-weather half needs a sample,
        // and only when the cache holds nothing for this target.
        guard ForecastWidgetFamilyPolicy.supportsForecast(family) else {
            if let current, target.matches(snapshot: current) { return cached }
            return DPIPWidgetSnapshotContent(
                snapshot: DPIPWidgetGalleryPreview.sample(at: date).snapshot,
                forecast: nil
            )
        }

        if let current, target.matches(snapshot: current), let forecast,
           forecast.sourceIdentifier == target.sourceIdentifier,
           forecast.regionCode == current.regionCode,
           ForecastWidgetExpiry.isUsable(
               forecast, at: date,
               calibratedTimeOffsetMilliseconds:
                   current.calibratedTimeOffsetMilliseconds
           ), !ForecastWidgetFamilyPolicy.visiblePoints(
               in: forecast,
               at: CurrentWeatherWidgetTimeCalibration(snapshot: current)
                   .calibratedDate(fromDeviceDate: date),
               observationTime: current.observationTime,
               family: family
           ).isEmpty {
            return cached
        }
        return DPIPWidgetGalleryPreview.sample(at: date)
    }

    func forecastSnapshot(
        for target: WidgetLocationTarget,
        currentSnapshot: CurrentWeatherWidgetSnapshot?,
        at date: Date,
        family: WidgetFamily
    ) -> ForecastWidgetSnapshot? {
        guard ForecastWidgetFamilyPolicy.supportsForecast(family),
              let currentSnapshot,
              target.matches(snapshot: currentSnapshot) else { return nil }
        return loadForecast(target, currentSnapshot.regionCode, date)
    }
}

enum DPIPWidgetProviderRuntime {
    static let appGroupContainerURL = FileManager.default.containerURL(
        forSecurityApplicationGroupIdentifier: "group.com.exptech.dpip.dpip.widgets"
    )
    private static let staleAfter = CurrentWeatherWidgetTimeline.defaultStaleAfter

    #if DEBUG
    static let refreshInterval: TimeInterval = 60
    #else
    static let refreshInterval: TimeInterval = 20 * 60
    #endif

    // This process-scoped dependency graph retains one clock for every
    // getTimeline call handled by the current extension process.
    static let shared: DPIPWidgetProviderDependencies = {
        let containerURL = appGroupContainerURL
        let snapshotStore = WidgetSnapshotStore(
            containerURL: containerURL
        )
        let loadSnapshot: DPIPWidgetTimelinePlanner.LoadSnapshot = {
            target in
            snapshotStore.loadCurrentWeatherSnapshot(for: target)
        }
        let forecastStore = containerURL.map {
            ForecastWidgetSnapshotStore(containerURL: $0)
        }
        let loadForecast: DPIPWidgetTimelinePlanner.LoadForecast = {
            target, regionCode, _ in
            forecastStore?.loadCandidate(for: target, regionCode: regionCode)
        }
        let weatherClient = CurrentWeatherClient()
        let forecastClient = ForecastClient()
        let refresh = containerURL.map { container in
            WeatherWidgetRefreshCoordinator(
                containerURL: container, interval: refreshInterval, clock: .shared,
                dependencies: .init(
                    loadObservation: loadSnapshot,
                    resolveSaved: { target in
                        guard let catalog = WidgetLocationCatalogStore(containerURL: container).load()
                        else { return .unavailable }
                        guard let location = SavedWidgetLocationResolver(catalog: catalog).resolve(target: target)
                        else { return .removed }
                        return .configured(location)
                    },
                    locationAuthorized: { WidgetCurrentLocationClient().isAuthorized() },
                    acquireLocation: { await WidgetCurrentLocationClient(timeout: 6).acquireLocation() },
                    resolveTownship: { WidgetTownshipResolverRuntime.shared?.resolve($0) },
                    townForRegion: { region in
                        guard let town = WidgetTownshipResolverRuntime.shared?.directory.township(regionCode: region)
                        else { return nil }
                        return WidgetResolvedWeatherLocation(
                            address: .currentLocation, regionCode: region, regionName: town.displayName,
                            latitude: town.latitude, longitude: town.longitude
                        )
                    },
                    fetchObservation: { try await weatherClient.fetch(latitude: $0, longitude: $1) },
                    fetchForecast: { try await forecastClient.fetch(regionCode: $0) }
                )
            )
        }

        return DPIPWidgetProviderDependencies(
            loadSnapshot: loadSnapshot,
            timelinePlanner: DPIPWidgetTimelinePlanner(
                staleAfter: staleAfter,
                refreshInterval: refreshInterval,
                loadSnapshot: loadSnapshot,
                loadForecast: { target, region, _ in
                    forecastStore?.loadCandidate(for: target, regionCode: region)
                },
                now: { Date.now },
                coordinator: refresh
            ),
            loadForecast: loadForecast
        )
    }()
}
