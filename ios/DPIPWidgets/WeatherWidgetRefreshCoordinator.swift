import Darwin
import Foundation

enum WeatherWidgetCacheEligibility: Equatable, Sendable {
    case notRequested
    case missing
    case invalid
    case fresh(until: Date)
    case due
    case stale
    case expired

    var needsTransfer: Bool {
        switch self {
        case .notRequested, .fresh: return false
        default: return true
        }
    }
}

enum WeatherWidgetProductOutcome: Equatable, Sendable {
    case notRequested, updated, cacheReused, unchanged, superseded
    case backoff, failed, cancelled, invalidated, unavailable, busy
}

struct WeatherWidgetProductRefresh: Sendable {
    var eligibility: WeatherWidgetCacheEligibility = .missing
    var outcome: WeatherWidgetProductOutcome = .cancelled
    var nextEligible: Date?
}

enum WeatherWidgetLocationRevocation: Equatable, Sendable {
    case persisted, alreadyInvalidated, superseded, cancelled, failed

    var outcome: WeatherWidgetProductOutcome {
        switch self {
        case .persisted, .alreadyInvalidated: return .invalidated
        case .superseded: return .superseded
        case .cancelled: return .cancelled
        case .failed: return .failed
        }
    }
}

struct WeatherWidgetRefreshReport: Sendable {
    var clock: WidgetClockSample
    var targetRemoved = false
    var forecastRemoved = false
    var readIdentity: WeatherRefreshIdentity?
    fileprivate(set) var locationRevocation: WeatherWidgetLocationRevocation?
    fileprivate var resolvedLocation: WidgetResolvedWeatherLocation?
    var observation = WeatherWidgetProductRefresh()
    var forecast = WeatherWidgetProductRefresh()

    init(clock: WidgetClockSample) {
        self.clock = clock
    }
}

/// Retains progress when the provider's deadline expires during one product.
private final class WeatherWidgetRefreshProgress: @unchecked Sendable {
    private let lock = NSLock()
    private var report: WeatherWidgetRefreshReport
    private var synchronization: Task<Bool, Never>?

    func synchronizeIfNeeded(_ clock: WidgetServerClock, authorization: WidgetPublicationAuthorization) async {
        guard authorization.isEligible, !(await clock.hasSynchronized) else { return }
        // Leave room for validation and atomic publication after a slow fix.
        let remaining = authorization.remainingNanoseconds
        guard remaining > 500_000_000 else { return }
        let budget = remaining - 500_000_000
        let attempt = lock.withLock {
            if let synchronization { return synchronization }
            let task = Task {
                authorization.isEligible ? await clock.synchronize(maximumWait: Double(budget) / 1e9) : false
            }
            synchronization = task
            return task
        }
        // An earlier provider can own the shared synchronization. Its timeout
        // must not consume this provider's remaining publication budget.
        _ = await WidgetPublicationAuthorization.run(
            budgetNanoseconds: budget, unavailable: false,
            wait: { try await WidgetPublicationAuthorization.waitForDeadline($0) }
        ) { _ in await attempt.value }
    }

    init(wantsForecast: Bool) {
        let milliseconds = Int64(Date.now.timeIntervalSince1970 * 1_000)
        report = WeatherWidgetRefreshReport(clock: .init(
            effectiveUnixMilliseconds: milliseconds, deviceUnixMilliseconds: milliseconds, source: .device
        ))
        if !wantsForecast {
            report.forecast = .init(eligibility: .notRequested, outcome: .notRequested)
        }
    }

    func resolved(_ location: WidgetResolvedWeatherLocation) {
        lock.withLock { report.resolvedLocation = location }
    }

    func sampled(_ clock: WidgetClockSample) {
        lock.withLock { report.clock = clock }
    }

    func set(_ value: WeatherWidgetProductRefresh, forecast: Bool) {
        lock.withLock {
            guard report.locationRevocation == nil else { return }
            if forecast { report.forecast = value } else { report.observation = value }
        }
    }

    func beginLocationRevocation() -> Bool {
        lock.withLock {
            guard report.locationRevocation == nil else { return false }
            // The provider may time out while another process holds the lock.
            setLocationRevocation(.cancelled, next: nil)
            return true
        }
    }

    func completeLocationRevocation(_ result: WeatherWidgetLocationRevocation, recoveryFloor: TimeInterval) {
        lock.withLock {
            let next = result == .failed ? report.clock.device.addingTimeInterval(recoveryFloor) : nil
            setLocationRevocation(result, next: next)
        }
    }

    private func setLocationRevocation(_ result: WeatherWidgetLocationRevocation, next: Date?) {
        report.locationRevocation = result
        report.observation.outcome = result.outcome
        report.observation.nextEligible = next
        if report.forecast.eligibility != .notRequested {
            report.forecast.outcome = result.outcome
            report.forecast.nextEligible = next
        }
    }

    func result() -> WeatherWidgetRefreshReport { lock.withLock { report } }
}

private enum WeatherWidgetTransport: Sendable {
    case observation(CurrentWeatherRemoteDTO)
    case forecast(ForecastRemoteDTO)
    case failed(next: Int64)
    case backoff(remaining: Int64)
    case cancelled, superseded
}

struct WeatherWidgetRefreshCoordinator: Sendable {
    enum SavedLocation: Equatable, Sendable {
        case configured(WidgetResolvedWeatherLocation)
        case unavailable, removed
    }

    struct Dependencies: Sendable {
        let loadObservation: @Sendable (WidgetLocationTarget) -> CurrentWeatherWidgetSnapshot?
        let resolveSaved: @Sendable (WidgetLocationTarget) -> SavedLocation
        let locationAuthorized: @MainActor @Sendable () -> Bool
        let acquireLocation: @MainActor @Sendable () async -> WidgetCurrentLocationResult
        let resolveTownship: @Sendable (WidgetCurrentLocation) -> WidgetResolvedWeatherLocation?
        let townForRegion: @Sendable (String) -> WidgetResolvedWeatherLocation?
        let fetchObservation: @Sendable (Double, Double) async throws -> CurrentWeatherRemoteDTO?
        let fetchForecast: @Sendable (String) async throws -> ForecastRemoteDTO
    }

    private typealias CheckPermission = @Sendable (WeatherRefreshIdentity?) async -> Bool

    private let dependencies: Dependencies
    private let containerURL: URL
    private let clock: WidgetServerClock
    private let interval: TimeInterval
    private let retry: WeatherWidgetRetryStore
    private let budget: UInt64
    private let monotonic: @Sendable () -> UInt64
    private let wait: @Sendable (UInt64) async throws -> Void
    private let scopes = WeatherWidgetRefreshScopes()
    private let transfers: WeatherWidgetFlights<URL, WeatherWidgetTransport>

    init(
        containerURL: URL, interval: TimeInterval, clock: WidgetServerClock,
        dependencies: Dependencies, activeTransfers: Int = 4,
        budget: UInt64 = WidgetPublicationAuthorization.weatherRefreshBudget,
        retry: WeatherWidgetRetryStore? = nil,
        monotonic: @escaping @Sendable () -> UInt64 = { clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW) },
        wait: @escaping @Sendable (UInt64) async throws -> Void = {
            try await WidgetPublicationAuthorization.waitForDeadline($0)
        }
    ) {
        self.containerURL = containerURL
        self.interval = interval
        self.clock = clock
        self.dependencies = dependencies
        self.budget = budget
        self.retry = retry ?? WeatherWidgetRetryStore(containerURL: containerURL, retryInterval: interval)
        self.monotonic = monotonic
        self.wait = wait
        transfers = .init(activeLimit: activeTransfers, pendingLimit: 24)
    }

    func refresh(target: WidgetLocationTarget, wantsForecast: Bool) async -> WeatherWidgetRefreshReport {
        let progress = WeatherWidgetRefreshProgress(wantsForecast: wantsForecast)
        _ = await WidgetPublicationAuthorization.run(
            budgetNanoseconds: budget, unavailable: false, now: monotonic, wait: wait
        ) { authorization in
            await perform(target: target, wantsForecast: wantsForecast, authorization: authorization, progress: progress)
            return true
        }
        let report = progress.result()
        #if DEBUG
        WidgetWeatherRefreshDiagnostics.log(
            "coordinated refresh observation=\(report.observation.outcome) forecast=\(report.forecast.outcome)"
        )
        #endif
        return report
    }

    #if DEBUG
    var transferCounts: (active: Int, pending: Int, waiters: Int) {
        get async { await transfers.counts }
    }
    #endif

    private var storage: CurrentWeatherSnapshotStorage { .init(containerURL: containerURL) }
    private var forecasts: ForecastWidgetSnapshotStore { .init(containerURL: containerURL) }

    private func perform(
        target: WidgetLocationTarget, wantsForecast: Bool,
        authorization: WidgetPublicationAuthorization, progress: WeatherWidgetRefreshProgress
    ) async {
        let sample = await clock.sample()
        progress.sampled(sample)
        guard authorization.isEligible else { return }
        func finish(_ outcome: WeatherWidgetProductOutcome) {
            progress.set(.init(outcome: outcome), forecast: false)
            if wantsForecast { progress.set(.init(outcome: outcome), forecast: true) }
        }
        guard let source = target.sourceIdentifier, let address = CurrentWeatherSnapshotAddress(sourceIdentifier: source)
        else { return finish(.invalidated) }
        let current = address == .currentLocation
        let publication = current ? authorization.child() : authorization
        let checkPermission: CheckPermission = { identity in
            guard publication.isEligible else { return false }
            if current, !(await dependencies.locationAuthorized()) {
                revokeLocation(identity: identity, authorization: authorization,
                               publication: publication, progress: progress)
                return false
            }
            return publication.isEligible
        }
        let identity = try? WeatherPublicationFence(containerURL: containerURL).refreshIdentity(for: address)
        guard await checkPermission(identity) else { return }
        guard let identity else { return finish(.failed) }

        let saved: WidgetResolvedWeatherLocation?
        if current {
            saved = nil
        } else {
            switch dependencies.resolveSaved(target) {
            case .configured(let location): saved = location
            case .unavailable: return finish(.unavailable)
            case .removed: return finish(.invalidated)
            }
        }
        let isConfigured: @Sendable () -> Bool = {
            guard let saved else { return current }
            return dependencies.resolveSaved(target) == .configured(saved)
        }

        let cached = dependencies.loadObservation(target)
        let region = saved?.regionCode ?? cached?.regionCode

        let matching = !current || identity.locationGeneration == nil || identity.locationRegion == region
        let obsCached = matching ? cached : nil
        let obsEligibility = observationEligibility(obsCached, at: sample)
        let fcEligibility = wantsForecast ? forecastEligibility(target, region: matching ? region : nil, at: sample)
            : .notRequested
        progress.set(initial(obsEligibility), forecast: false)
        progress.set(initial(fcEligibility), forecast: true)
        guard obsEligibility.needsTransfer || fcEligibility.needsTransfer else { return }

        guard let scope = scopes.acquire(address: address, identity: identity, saved: saved) else {
            if obsEligibility.needsTransfer { progress.set(.init(eligibility: obsEligibility, outcome: .busy), forecast: false) }
            if fcEligibility.needsTransfer { progress.set(.init(eligibility: fcEligibility, outcome: .busy), forecast: true) }
            return
        }
        defer { scopes.release(scope, address: address) }

        // A valid current-location receipt can support a forecast while a fix
        // is temporarily unavailable. A confirmed denial never uses it.
        var location = saved
        var locationToken: CurrentWeatherSnapshotWriteToken?
        var resolvedLocation = false
        if current {
            let known = (identity.locationRegion ?? region).flatMap(dependencies.townForRegion)
            let obsBlocked = obsEligibility.needsTransfer && known
                .flatMap { try? CurrentWeatherClient().makeURL(latitude: $0.latitude, longitude: $0.longitude) }
                .map { retry.remaining(for: $0, sample: sample) > 0 } == true
            let fcBlocked = fcEligibility.needsTransfer && (known?.regionCode)
                .flatMap { try? ForecastClient().makeURL(regionCode: $0) }
                .map { retry.remaining(for: $0, sample: sample) > 0 } == true
            if (!obsEligibility.needsTransfer || obsBlocked) && (!fcEligibility.needsTransfer || fcBlocked),
               let known, !retry.canRecheckLocation() {
                location = known
            } else {
                guard let token = scope.observationToken({
                    try? storage.beginWrite(for: address, authorization: publication, refreshIdentity: identity)
                }) else {
                    if await checkPermission(identity) { finish(.superseded) }
                    return
                }
                let fix = await scope.location(
                    remaining: authorization.remainingNanoseconds, now: monotonic,
                    resolve: dependencies.acquireLocation
                )
                guard authorization.isEligible else { return }
                retry.noteLocationCheck()
                if fix == .unavailable {
                    revokeLocation(identity: identity, token: token, authorization: authorization,
                                   publication: publication, progress: progress)
                    return
                }
                guard await checkPermission(identity) else { return }
                if case .acquired(let point) = fix, let resolved = dependencies.resolveTownship(point) {
                    do {
                        try storage.recordCurrentLocation(resolved.regionCode, using: token, authorization: publication)
                    } catch {
                        if await checkPermission(identity) { finish(.superseded) }
                        return
                    }
                    location = resolved
                    resolvedLocation = true
                } else {
                    location = matching ? known : nil
                }
                locationToken = token
            }
        }
        guard authorization.isEligible else { return }
        guard let location else {
            if obsEligibility.needsTransfer {
                progress.set(.init(eligibility: obsEligibility, outcome: .unavailable), forecast: false)
            }
            if fcEligibility.needsTransfer {
                progress.set(.init(eligibility: fcEligibility, outcome: .unavailable), forecast: true)
            }
            return
        }
        progress.resolved(location)
        guard isConfigured() else { return finish(.invalidated) }

        guard let latest = try? WeatherPublicationFence(containerURL: containerURL).refreshIdentity(for: address) else {
            if await checkPermission(identity) { finish(.failed) }
            return
        }
        guard identity.matchesTarget(latest, allowingLocationGeneration: locationToken?.generation),
              !current || latest.locationGeneration == nil || latest.locationRegion == location.regionCode
        else { return finish(.invalidated) }
        let forecastIdentity = WeatherRefreshIdentity(
            observationEpoch: latest.observationEpoch, targetEpoch: latest.targetEpoch,
            forecastEpoch: identity.forecastEpoch, locationRegion: latest.locationRegion,
            locationGeneration: latest.locationGeneration
        )

        // A cache may have been published while location was resolving.
        let observation = dependencies.loadObservation(target)
        let sameRegion = observation?.regionCode == location.regionCode ? observation : nil
        let obs = observationEligibility(sameRegion, at: sample)
        let fc = wantsForecast ? forecastEligibility(target, region: location.regionCode, at: sample) : .notRequested
        progress.set(initial(obs), forecast: false)
        progress.set(initial(fc), forecast: true)

        let currentToken = locationToken
        let canPublishObservation = !current || resolvedLocation
        let observationHeld = sameRegion == nil && (try? CurrentWeatherClient().makeURL(
            latitude: location.latitude, longitude: location.longitude
        )).map { retry.remaining(for: $0, sample: sample) > 0 } == true
        let observationWork = Task {
            guard obs.needsTransfer else { return nil as CurrentWeatherSnapshotWriteToken? }
            return await refreshObservation(
                location, eligibility: obs, scope: scope, identity: latest,
                currentToken: currentToken, canPublish: canPublishObservation,
                authorization: publication, configured: isConfigured, checkPermission: checkPermission, progress: progress
            )
        }
        await withTaskCancellationHandler {
            if fc.needsTransfer, sameRegion == nil && (observationHeld || !canPublishObservation) {
                progress.set(.init(eligibility: fc, outcome: observationHeld ? .backoff : .unavailable), forecast: true)
            } else if fc.needsTransfer {
                await refreshForecast(
                    target, region: location.regionCode, eligibility: fc, identity: forecastIdentity, scope: scope,
                    observationWork: observationWork, authorization: publication,
                    configured: isConfigured, checkPermission: checkPermission, progress: progress
                )
            }
            _ = await observationWork.value
        } onCancel: {
            observationWork.cancel()
        }
    }

    func identity(for target: WidgetLocationTarget) -> WeatherRefreshIdentity? {
        guard let source = target.sourceIdentifier,
              let address = CurrentWeatherSnapshotAddress(sourceIdentifier: source) else { return nil }
        return try? WeatherPublicationFence(containerURL: containerURL).refreshIdentity(for: address)
    }

    /// After the provider reloads the cache, project both products from one
    /// new sample. This never requests a fix, synchronization or transport.
    func revalidated(
        _ result: WeatherWidgetRefreshReport, target: WidgetLocationTarget,
        observation: CurrentWeatherWidgetSnapshot?, forecast: ForecastWidgetSnapshot?
    ) async -> WeatherWidgetRefreshReport {
        let sample = await clock.sample()
        var report = result
        report.clock = sample
        let latest = identity(for: target)
        if let before = result.readIdentity {
            report.targetRemoved = latest.map { !before.matchesTarget($0) } ?? true
            report.forecastRemoved = latest?.forecastEpoch != before.forecastEpoch
        }
        if report.locationRevocation == .failed || report.locationRevocation == .cancelled {
            // This is a local fence retry. Transport still checks the durable
            // Retry-After and backoff before sending any request.
            let next = sample.device.addingTimeInterval(DPIPWidgetTimelinePlanner.recoveryFloor(interval: interval))
            report.observation.nextEligible = next
            if report.forecast.eligibility != .notRequested { report.forecast.nextEligible = next }
            return report
        }
        let location: WidgetResolvedWeatherLocation?
        switch target {
        case .saved:
            switch dependencies.resolveSaved(target) {
            case .configured(let saved): location = saved
            case .removed:
                location = nil
                report.targetRemoved = true
            case .unavailable: location = nil
            }
        case .currentLocation:
            let region = latest?.locationRegion ?? result.resolvedLocation?.regionCode ?? observation?.regionCode
            location = region.flatMap(dependencies.townForRegion) ?? result.resolvedLocation
        case .invalid:
            location = nil
        }

        func next(_ state: WeatherWidgetCacheEligibility, url: URL?) -> Date? {
            let cached = initial(state).nextEligible
            guard let url else { return cached }
            let delay = retry.remaining(for: url, sample: sample)
            guard delay > 0 else { return cached }
            return max(cached ?? sample.device, sample.device.addingTimeInterval(Double(delay) / 1_000))
        }

        let matching = !report.targetRemoved && (location == nil || observation?.regionCode == location?.regionCode)
        report.observation.nextEligible = next(observationEligibility(matching ? observation : nil, at: sample), url: location.flatMap {
            try? CurrentWeatherClient().makeURL(latitude: $0.latitude, longitude: $0.longitude)
        })
        if report.forecast.eligibility != .notRequested {
            let region = location?.regionCode ?? observation?.regionCode
            report.forecast.nextEligible = next(forecastEligibility(matching && !report.forecastRemoved ? forecast : nil, at: sample), url: region.flatMap {
                try? ForecastClient().makeURL(regionCode: $0)
            })
            if (!matching || observation == nil), let hold = report.observation.nextEligible {
                report.forecast.nextEligible = max(hold, report.forecast.nextEligible ?? sample.device)
            }
        }
        return report
    }

    private func observationEligibility(
        _ observation: CurrentWeatherWidgetSnapshot?, at time: WidgetClockSample
    ) -> WeatherWidgetCacheEligibility {
        guard let observation else { return .missing }
        guard WidgetResolvedWeatherLocationValidation.isValidRegionCode(observation.regionCode),
              observation.observationTime > 0 else { return .invalid }
        let date = Date(timeIntervalSince1970: Double(observation.observationTime))
        let age = time.effective.timeIntervalSince(date)
        guard age >= -ForecastWidgetExpiry.maximumFutureSkew else { return .invalid }
        let stale = CurrentWeatherWidgetTimeline.defaultStaleAfter
        if age >= stale { return .stale }
        let remaining = min(stale, interval) - age
        return remaining > 0 ? .fresh(until: time.device.addingTimeInterval(remaining)) : .due
    }

    private func forecastEligibility(
        _ target: WidgetLocationTarget, region: String?, at time: WidgetClockSample
    ) -> WeatherWidgetCacheEligibility {
        guard let region, let snapshot = forecasts.loadCandidate(for: target, regionCode: region) else { return .missing }
        return forecastEligibility(snapshot, at: time)
    }

    private func forecastEligibility(
        _ snapshot: ForecastWidgetSnapshot?, at time: WidgetClockSample
    ) -> WeatherWidgetCacheEligibility {
        guard let snapshot else { return .missing }
        switch ForecastWidgetExpiry.freshness(of: snapshot, at: time.effective) {
        case .stale: return .stale
        case .expired: return .expired
        case .fresh:
            let remaining = ForecastWidgetExpiry.staleDate(for: snapshot).timeIntervalSince(time.effective)
            return .fresh(until: time.device.addingTimeInterval(remaining))
        }
    }

    private func initial(_ eligibility: WeatherWidgetCacheEligibility) -> WeatherWidgetProductRefresh {
        switch eligibility {
        case .notRequested: return .init(eligibility: eligibility, outcome: .notRequested)
        case .fresh(let date): return .init(eligibility: eligibility, outcome: .cacheReused, nextEligible: date)
        default: return .init(eligibility: eligibility)
        }
    }

    private func revokeLocation(
        identity: WeatherRefreshIdentity?, token: CurrentWeatherSnapshotWriteToken? = nil,
        authorization: WidgetPublicationAuthorization, publication: WidgetPublicationAuthorization,
        progress: WeatherWidgetRefreshProgress
    ) {
        // End this consumer's publication rights before touching storage.
        // Other subscribers retain their own leases, including on a shared URL.
        publication.revoke()
        guard progress.beginLocationRevocation() else { return }
        let result = persistLocationRevocation(identity: identity, token: token, authorization: authorization)
        progress.completeLocationRevocation(result, recoveryFloor: DPIPWidgetTimelinePlanner.recoveryFloor(interval: interval))
    }

    private func persistLocationRevocation(
        identity: WeatherRefreshIdentity?, token: CurrentWeatherSnapshotWriteToken?,
        authorization: WidgetPublicationAuthorization
    ) -> WeatherWidgetLocationRevocation {
        guard authorization.isEligible else { return .cancelled }
        guard let identity else { return .failed }
        let address = CurrentWeatherSnapshotAddress.currentLocation
        let fence = WeatherPublicationFence(containerURL: containerURL)
        func verifyInvalidation() throws -> WeatherWidgetLocationRevocation {
            let latest = try fence.refreshIdentity(for: address)
            guard latest.locationRegion == nil, let generation = latest.locationGeneration,
                  identity.matchesTarget(latest, allowingLocationGeneration: generation)
            else { return .superseded }
            return .alreadyInvalidated
        }

        do {
            if identity.locationRegion == nil, identity.locationGeneration != nil {
                return try verifyInvalidation()
            }
            let token = try token ?? storage.beginWrite(for: address, authorization: authorization, refreshIdentity: identity)
            try storage.recordCurrentLocation(nil, using: token, authorization: authorization)
            return .persisted
        } catch CurrentWeatherSnapshotStorageError.invalidWriteToken {
            guard authorization.isEligible else { return .cancelled }
            do { return try verifyInvalidation() } catch { return .failed }
        } catch {
            // The old durable receipt can still be visible to another process.
            return .failed
        }
    }

    private func transfer(
        url: URL, address: CurrentWeatherSnapshotAddress, identity: WeatherRefreshIdentity,
        scope: WeatherWidgetRefreshScope, forecast: Bool, configured: @escaping @Sendable () -> Bool,
        authorization: WidgetPublicationAuthorization, checkPermission: @escaping CheckPermission,
        fetch: @escaping @Sendable () async throws -> WeatherWidgetTransport
    ) async -> WeatherWidgetTransport? {
        guard authorization.isEligible else { return nil }
        let epoch = forecast ? identity.forecastEpoch : nil
        if let result = scope.completed(url, epoch: epoch) { return result }
        let binding = WeatherWidgetTransferIdentity(source: address.sourceIdentifier, scope: scope.id,
            observations: identity.observationEpoch, forecasts: forecast ? identity.forecastEpoch : nil)
        let result = await transfers.value(for: url, authorization: authorization, binding: binding, canStart: {
            guard await checkPermission(identity), configured(),
                  let latest = try? WeatherPublicationFence(containerURL: containerURL).refreshIdentity(for: address),
                  identity.matchesTarget(latest), !forecast || identity.forecastEpoch == latest.forecastEpoch
            else { return false }
            return authorization.isEligible
        }, prepareAdmission: {
            let sample = await clock.sample()
            return {
                let remaining = retry.remaining(for: url, sample: sample)
                return remaining > 0 ? .backoff(remaining: remaining) : nil
            }
        }, onResult: { result, deadline in
            switch result {
            case .observation, .forecast: scope.retain(result, for: url, epoch: epoch, until: deadline)
            default: break
            }
        }, onTimeout: {
            retry.failed(url)
        }) {
            guard !Task.isCancelled, authorization.remainingNanoseconds > 0 else { return .cancelled }
            do {
                if let completed = scope.completed(url, epoch: epoch) { return completed }
                return try await fetch()
            } catch let instruction as WeatherWidgetRetryAfter {
                return .failed(next: retry.failed(url, instruction: instruction, sample: await clock.sample()))
            } catch {
                guard !Task.isCancelled else { return .cancelled }
                return .failed(next: retry.failed(url))
            }
        }
        // A saved subscriber can own admission for the shared URL. A
        // failed response skips the publication checks, but a permission
        // change must still invalidate the current-location receipt.
        switch result {
        case .observation, .forecast: break
        default:
            guard await checkPermission(identity) else { return nil }
        }
        // A queued transfer can lose its identity before a permit is
        // available. Distinguish supersession from actual queue pressure.
        if case nil = result, authorization.isEligible,
           let latest = try? WeatherPublicationFence(containerURL: containerURL).refreshIdentity(for: address),
           !identity.matchesTarget(latest) || (forecast && identity.forecastEpoch != latest.forecastEpoch) {
            return .superseded
        }
        return result
    }

    private func transportOutcome(
        _ result: WeatherWidgetTransport?, eligibility: WeatherWidgetCacheEligibility,
        sample: WidgetClockSample, authorization: WidgetPublicationAuthorization
    ) -> WeatherWidgetProductRefresh {
        let outcome: WeatherWidgetProductOutcome
        let next: Date?
        switch result {
        case .backoff(let remaining):
            outcome = .backoff
            next = sample.device.addingTimeInterval(Double(remaining) / 1_000)
        case .failed(let remaining):
            outcome = .failed
            next = sample.device.addingTimeInterval(Double(remaining) / 1_000)
        case .superseded:
            outcome = .superseded
            next = nil
        case .cancelled:
            outcome = .cancelled
            next = nil
        case nil:
            outcome = authorization.isEligible ? .busy : .cancelled
            next = nil
        default:
            outcome = .failed
            next = nil
        }
        return .init(eligibility: eligibility, outcome: outcome, nextEligible: next)
    }

    private func refreshObservation(
        _ location: WidgetResolvedWeatherLocation, eligibility: WeatherWidgetCacheEligibility,
        scope: WeatherWidgetRefreshScope, identity: WeatherRefreshIdentity,
        currentToken: CurrentWeatherSnapshotWriteToken?, canPublish: Bool,
        authorization: WidgetPublicationAuthorization, configured: @escaping @Sendable () -> Bool,
        checkPermission: @escaping CheckPermission, progress: WeatherWidgetRefreshProgress
    ) async -> CurrentWeatherSnapshotWriteToken? {
        func finish(_ outcome: WeatherWidgetProductOutcome, next: Date? = nil) {
            progress.set(.init(eligibility: eligibility, outcome: outcome, nextEligible: next), forecast: false)
        }
        guard let url = try? CurrentWeatherClient().makeURL(latitude: location.latitude, longitude: location.longitude)
        else { finish(.invalidated); return nil }
        guard authorization.isEligible else { return nil }
        let remaining = retry.remaining(for: url, sample: await clock.sample())
        guard await checkPermission(identity) else { return nil }
        if remaining > 0 {
            finish(.backoff, next: (await clock.sample()).device.addingTimeInterval(Double(remaining) / 1_000))
            return nil
        }
        guard canPublish else { finish(.unavailable); return nil }
        let token = currentToken ?? scope.observationToken {
            try? storage.beginWrite(for: location.address, authorization: authorization, refreshIdentity: identity) {
                _ in configured()
            }
        }
        guard authorization.isEligible else { return nil }
        guard let token else {
            if await checkPermission(identity) { finish(configured() ? .superseded : .invalidated) }
            return nil
        }

        async let time: Void = progress.synchronizeIfNeeded(clock, authorization: authorization)
        let result = await transfer(url: url, address: location.address, identity: identity, scope: scope,
                                    forecast: false, configured: configured, authorization: authorization,
                                    checkPermission: checkPermission) {
            guard let response = try await dependencies.fetchObservation(location.latitude, location.longitude),
                  response.time > 0 else { throw CurrentWeatherClientError.invalidResponse }
            return .observation(response)
        }
        guard case .observation(let dto) = result else {
            progress.set(transportOutcome(result, eligibility: eligibility, sample: await clock.sample(),
                                          authorization: authorization), forecast: false)
            return nil
        }
        _ = await time
        let received = await clock.sample()
        progress.sampled(received)
        guard await checkPermission(identity) else { return nil }
        // A seconds/milliseconds mix-up must never become the durable
        // high-water mark against which all later observations are ordered.
        guard Double(dto.time) <= received.effective.timeIntervalSince1970 + ForecastWidgetExpiry.maximumFutureSkew else {
            let delay = retry.failed(url)
            finish(.failed, next: received.device.addingTimeInterval(Double(delay) / 1_000))
            return nil
        }
        let target = WidgetLocationTarget(identifier: location.address.sourceIdentifier)
        let snapshot = CurrentWeatherWidgetSnapshotFactory.make(
            observation: dto, location: location, time: received.snapshotTime
        )
        do {
            let result = try CurrentWeatherWidgetSnapshotWriter(containerURL: containerURL).write(
                snapshot, using: token, authorization: authorization,
                trustedNow: received.source == .device ? nil : received.effective, validateTarget: configured
            )
            let outcome: WeatherWidgetProductOutcome
            let published = result == .written ? snapshot : dependencies.loadObservation(target)
            if result == .written {
                outcome = .updated
            } else {
                let same = published?.regionCode == snapshot.regionCode
                    && published?.observationTime == snapshot.observationTime
                outcome = same ? .unchanged : .superseded
            }
            let next = initial(observationEligibility(published, at: received)).nextEligible
            // A successful response may still contain the same due reading.
            // Another provider callback must not immediately request it again.
            let eligible = next ?? received.device.addingTimeInterval(Double(retry.failed(url)) / 1_000)
            finish(outcome, next: eligible)
            // Another subscriber may have published with this very token.
            // The forecast store checks the committed generation under lock.
            return token
        } catch CurrentWeatherSnapshotStorageError.invalidWriteToken {
            finish(authorization.isEligible ? .superseded : .cancelled)
        } catch {
            finish(.failed)
        }
        return nil
    }

    private func refreshForecast(
        _ target: WidgetLocationTarget, region: String, eligibility: WeatherWidgetCacheEligibility,
        identity: WeatherRefreshIdentity, scope: WeatherWidgetRefreshScope,
        observationWork: Task<CurrentWeatherSnapshotWriteToken?, Never>,
        authorization: WidgetPublicationAuthorization,
        configured: @escaping @Sendable () -> Bool, checkPermission: @escaping CheckPermission,
        progress: WeatherWidgetRefreshProgress
    ) async {
        func finish(_ outcome: WeatherWidgetProductOutcome, next: Date? = nil) {
            progress.set(.init(eligibility: eligibility, outcome: outcome, nextEligible: next), forecast: true)
        }
        guard let url = try? ForecastClient().makeURL(regionCode: region), authorization.isEligible else { return }
        let remaining = retry.remaining(for: url, sample: await clock.sample())
        guard await checkPermission(identity) else { return }
        if remaining > 0 {
            finish(.backoff, next: (await clock.sample()).device.addingTimeInterval(Double(remaining) / 1_000))
            return
        }
        let publication = try? forecasts.beginPublication(for: target, refreshIdentity: identity, validateTarget: configured)
        guard let source = target.sourceIdentifier, let address = CurrentWeatherSnapshotAddress(sourceIdentifier: source)
        else { finish(.invalidated); return }
        async let time: Void = progress.synchronizeIfNeeded(clock, authorization: authorization)
        let result = await transfer(url: url, address: address, identity: identity, scope: scope,
                                    forecast: true, configured: configured, authorization: authorization,
                                    checkPermission: checkPermission) {
            let response = try await dependencies.fetchForecast(region)
            guard !response.points.isEmpty else { throw ForecastClientError.invalidResponse }
            return .forecast(response)
        }
        guard case .forecast(let dto) = result else {
            progress.set(transportOutcome(result, eligibility: eligibility, sample: await clock.sample(),
                                          authorization: authorization), forecast: true)
            return
        }
        _ = await time
        let received = await clock.sample()
        progress.sampled(received)
        guard await checkPermission(identity) else { return }
        let effective = received.effective
        guard let snapshot = ForecastWidgetSnapshot(
            sourceIdentifier: target.sourceIdentifier ?? "", regionCode: region, updateTime: dto.updateTime,
            receivedAt: received.deviceUnixMilliseconds, points: dto.points
        ), ForecastWidgetExpiry.isUsable(snapshot, at: effective)
        else {
            let delay = retry.failed(url)
            finish(.failed, next: received.device.addingTimeInterval(Double(delay) / 1_000))
            return
        }

        func commit(_ publication: ForecastWidgetRefreshService.Publication?) -> Bool {
            guard let publication, publication.observation.regionCode == region,
                  authorization.isEligible else { return false }
            return (try? publication.commit(snapshot, authorization, trustedNow: received.source == .device ? nil : effective)) == true
        }

        let freshFor = ForecastWidgetExpiry.staleDate(for: snapshot).timeIntervalSince(effective)
        let next = received.device.addingTimeInterval(freshFor > 0 ? freshFor : Double(retry.failed(url)) / 1_000)
        if commit(publication) {
            finish(.updated, next: next)
            return
        }
        guard await checkPermission(identity) else { return }
        if let cached = forecasts.loadCandidate(for: target, regionCode: region),
           cached.updateTime >= snapshot.updateTime, ForecastWidgetExpiry.isUsable(cached, at: effective) {
            finish(cached.updateTime == snapshot.updateTime ? .unchanged : .superseded, next: next)
            return
        }
        // A cold forecast, or one racing our own observation write, may bind
        // to the exact snapshot written by this round. Never rebind to a
        // coincidentally matching region written by another generation.
        let token = await observationWork.value
        guard await checkPermission(identity) else { return }
        if let token, commit(try? forecasts.beginPublication(
            for: target, refreshIdentity: identity, following: token, validateTarget: configured
        )) {
            finish(.updated, next: next)
        } else {
            finish(configured() ? .superseded : .invalidated)
        }
    }
}

private final class WeatherWidgetRefreshScope: @unchecked Sendable {
    let id = UUID()
    let identity: WeatherRefreshIdentity
    let saved: WidgetResolvedWeatherLocation?
    private let lock = NSLock()
    // A completed HTTP response can still be waiting for calibration or
    // the paired observation. Keep it only within this live refresh scope.
    private var responses: [URL: (WeatherWidgetTransport, UUID?, WidgetPublicationAuthorization)] = [:]

    func retain(_ value: WeatherWidgetTransport, for url: URL, epoch: UUID?, until deadline: WidgetPublicationAuthorization) {
        lock.withLock { responses[url] = (value, epoch, deadline) }
    }

    func completed(_ url: URL, epoch: UUID?) -> WeatherWidgetTransport? {
        lock.withLock {
            guard let (value, storedEpoch, deadline) = responses[url], storedEpoch == epoch,
                  deadline.remainingNanoseconds > 0 else { return nil }
            return value
        }
    }

    private var token: CurrentWeatherSnapshotWriteToken?
    private var resolving: Task<Void, Never>?
    private var resolved: WidgetCurrentLocationResult?
    private var locationWaiters: [UUID: AsyncStream<WidgetCurrentLocationResult>.Continuation] = [:]

    init(identity: WeatherRefreshIdentity, saved: WidgetResolvedWeatherLocation?) {
        self.identity = identity
        self.saved = saved
    }

    func matches(_ candidate: WeatherRefreshIdentity, saved: WidgetResolvedWeatherLocation?) -> Bool {
        lock.withLock {
            self.saved == saved
                && identity.matchesTarget(candidate, allowingLocationGeneration: token?.generation)
        }
    }

    func observationToken(_ create: () -> CurrentWeatherSnapshotWriteToken?) -> CurrentWeatherSnapshotWriteToken? {
        lock.withLock {
            if let token { return token }
            token = create()
            return token
        }
    }

    func location(
        remaining: UInt64, now: @escaping @Sendable () -> UInt64,
        resolve: @escaping @MainActor @Sendable () async -> WidgetCurrentLocationResult
    ) async -> WidgetCurrentLocationResult? {
        let (stream, continuation) = AsyncStream<WidgetCurrentLocationResult>.makeStream(bufferingPolicy: .bufferingOldest(1))
        let waiter = UUID()
        lock.withLock {
            if let resolved {
                continuation.yield(resolved)
                continuation.finish()
                return
            }
            locationWaiters[waiter] = continuation
            if resolving == nil {
                let lease = WidgetPublicationAuthorization(budgetNanoseconds: remaining, now: now)
                resolving = Task {
                    let fix = await resolve()
                    let result: WidgetCurrentLocationResult = lease.isEligible ? fix : .timedOut
                    lock.withLock {
                        resolved = result
                        for waiter in locationWaiters.values {
                            waiter.yield(result)
                            waiter.finish()
                        }
                        locationWaiters.removeAll()
                        resolving = nil
                    }
                }
            }
        }
        var iterator = stream.makeAsyncIterator()
        let result = await iterator.next()
        lock.withLock { locationWaiters[waiter] = nil }
        return result
    }

    func stop() {
        lock.withLock {
            resolving?.cancel()
        }
    }
}

private final class WeatherWidgetRefreshScopes: @unchecked Sendable {
    private struct Entry {
        let scope: WeatherWidgetRefreshScope
        var users: Int
    }

    private let lock = NSLock()
    private var active: [CurrentWeatherSnapshotAddress: [Entry]] = [:]
    private var count = 0

    func acquire(
        address: CurrentWeatherSnapshotAddress, identity: WeatherRefreshIdentity, saved: WidgetResolvedWeatherLocation?
    ) -> WeatherWidgetRefreshScope? {
        lock.withLock {
            guard count < 64 else { return nil }
            count += 1
            if let index = active[address]?.firstIndex(where: { $0.scope.matches(identity, saved: saved) }) {
                active[address]?[index].users += 1
                return active[address]?[index].scope
            }
            let scope = WeatherWidgetRefreshScope(identity: identity, saved: saved)
            active[address, default: []].append(Entry(scope: scope, users: 1))
            return scope
        }
    }

    func release(_ scope: WeatherWidgetRefreshScope, address: CurrentWeatherSnapshotAddress) {
        let last = lock.withLock {
            guard let index = active[address]?.firstIndex(where: { $0.scope === scope }) else { return false }
            count -= 1
            active[address]?[index].users -= 1
            guard active[address]?[index].users == 0 else { return false }
            active[address]?.remove(at: index)
            if active[address]?.isEmpty == true { active.removeValue(forKey: address) }
            return true
        }
        if last { scope.stop() }
    }
}
