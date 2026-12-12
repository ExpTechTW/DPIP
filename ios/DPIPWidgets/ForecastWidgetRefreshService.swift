import Foundation

/// Forecast failures are independent of current-weather refresh and cache.
struct ForecastWidgetRefreshService: Sendable {
    typealias Fetch = @Sendable (String) async throws -> ForecastRemoteDTO
    typealias Begin = @Sendable (WidgetLocationTarget) throws -> Publication?
    typealias Now = @Sendable () -> Date

    struct Publication: Sendable {
        let observation: CurrentWeatherWidgetSnapshot
        let publish: @Sendable (ForecastWidgetSnapshot, WidgetPublicationAuthorization, Date?) throws -> Bool

        func commit(_ snapshot: ForecastWidgetSnapshot, _ authorization: WidgetPublicationAuthorization,
                    trustedNow: Date? = nil) throws -> Bool {
            try publish(snapshot, authorization, trustedNow)
        }
    }

    let fetch: Fetch
    let begin: Begin
    let now: Now

    func refresh(target: WidgetLocationTarget, regionCode: String) async {
        _ = await WidgetPublicationAuthorization.run(
            budgetNanoseconds: WidgetPublicationAuthorization.weatherRefreshBudget, unavailable: false
        ) { authorization in
            guard let publication = try? begin(target),
                  target.matches(snapshot: publication.observation),
                  publication.observation.regionCode == regionCode,
                  authorization.isEligible,
                  let response = try? await fetch(regionCode),
                  !response.points.isEmpty
            else { return false }

            let received = now()
            guard let snapshot = ForecastWidgetSnapshot(
                sourceIdentifier: target.sourceIdentifier ?? "",
                regionCode: regionCode,
                updateTime: response.updateTime,
                receivedAt: Int64(received.timeIntervalSince1970 * 1_000),
                points: response.points
            ), ForecastWidgetExpiry.isUsable(
                snapshot, at: received,
                calibratedTimeOffsetMilliseconds: publication.observation.calibratedTimeOffsetMilliseconds
            ) else { return false }
            return (try? publication.commit(snapshot, authorization)) ?? false
        }
    }
}
