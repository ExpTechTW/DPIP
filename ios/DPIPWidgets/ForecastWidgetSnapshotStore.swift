import Foundation

/// Independent per-target forecast cache in the App Group.
struct ForecastWidgetSnapshotStore: Sendable {
    private static let maximumPayloadSize = 128 * 1024
    let containerURL: URL

    func snapshotURL(for target: WidgetLocationTarget) -> URL? {
        guard let source = target.sourceIdentifier,
              let address = CurrentWeatherSnapshotAddress(
                  sourceIdentifier: source
              ) else { return nil }
        return ForecastSnapshotLocation
            .directoryURL(in: containerURL)
            .appendingPathComponent(address.filename)
    }

    func load(
        for target: WidgetLocationTarget,
        regionCode: String,
        at date: Date,
        calibratedTimeOffsetMilliseconds: Int = 0
    ) -> ForecastWidgetSnapshot? {
        try? WeatherPublicationFence(containerURL: containerURL).withState { _ in
            loadUnlocked(for: target, regionCode: regionCode, at: date,
                         calibratedTimeOffsetMilliseconds: calibratedTimeOffsetMilliseconds)
        }
    }

    func loadCandidate(for target: WidgetLocationTarget, regionCode: String) -> ForecastWidgetSnapshot? {
        try? WeatherPublicationFence(containerURL: containerURL).withState { _ in
            loadUnlocked(for: target, regionCode: regionCode, at: nil,
                         calibratedTimeOffsetMilliseconds: 0)
        }
    }

    private func loadUnlocked(
        for target: WidgetLocationTarget, regionCode: String, at date: Date?,
        calibratedTimeOffsetMilliseconds: Int
    ) -> ForecastWidgetSnapshot? {
        guard let url = snapshotURL(for: target),
              let attributes = try? FileManager.default.attributesOfItem(
                  atPath: url.path
              ),
              let size = attributes[.size] as? NSNumber,
              size.intValue <= Self.maximumPayloadSize,
              let data = try? Data(contentsOf: url),
              data.count <= Self.maximumPayloadSize,
              let snapshot = try? JSONDecoder().decode(
                  ForecastWidgetSnapshot.self,
                  from: data
              ),
              snapshot.sourceIdentifier == target.sourceIdentifier,
              snapshot.regionCode == regionCode,
              date.map({ ForecastWidgetExpiry.isUsable(
                  snapshot, at: $0,
                  calibratedTimeOffsetMilliseconds: calibratedTimeOffsetMilliseconds
              ) }) ?? true
        else { return nil }
        return snapshot
    }

    func beginPublication(
        for target: WidgetLocationTarget,
        refreshIdentity: WeatherRefreshIdentity? = nil,
        following token: CurrentWeatherSnapshotWriteToken? = nil,
        validateTarget: @escaping @Sendable () -> Bool = { true }
    ) throws
        -> ForecastWidgetRefreshService.Publication?
    {
        guard let source = target.sourceIdentifier,
              let address = CurrentWeatherSnapshotAddress(sourceIdentifier: source),
              isConfigured(target), validateTarget(),
              let (token, bytes) = try CurrentWeatherSnapshotStorage(containerURL: containerURL)
                .observationForForecast(at: address, refreshIdentity: refreshIdentity, following: token),
              let observation = try? JSONDecoder().decode(CurrentWeatherWidgetSnapshot.self, from: bytes),
              target.matches(snapshot: observation)
        else { return nil }
        return .init(observation: observation, publish: { snapshot, authorization, trustedNow in
            guard snapshot.sourceIdentifier == source,
                  snapshot.regionCode == observation.regionCode else { return false }
            return try CurrentWeatherSnapshotStorage(containerURL: containerURL)
                .publishForecast(for: token) { _ in
                    guard isConfigured(target), validateTarget() else { return false }
                    return try replace(snapshot, for: target, authorization: authorization, trustedNow: trustedNow)
                }
        })
    }

    private func isConfigured(_ target: WidgetLocationTarget) -> Bool {
        switch target {
        case .currentLocation: return true
        case .invalid: return false
        case .saved:
            let catalog = WidgetLocationCatalogStore(containerURL: containerURL).load()
            return SavedWidgetLocationResolver(catalog: catalog).resolve(target: target) != nil
        }
    }

    #if DEBUG
    /// Fixture seeding and direct cache-ordering tests.
    @discardableResult
    func write(_ snapshot: ForecastWidgetSnapshot, for target: WidgetLocationTarget) throws -> Bool {
        try WeatherPublicationFence(containerURL: containerURL).withState { _ in
            try replace(snapshot, for: target, authorization: nil)
        }
    }
    #endif

    private func replace(
        _ snapshot: ForecastWidgetSnapshot, for target: WidgetLocationTarget,
        authorization: WidgetPublicationAuthorization?, trustedNow: Date? = nil
    ) throws -> Bool {
        guard snapshot.sourceIdentifier == target.sourceIdentifier,
              let url = snapshotURL(for: target) else { return false }
        let data = try JSONEncoder().encode(snapshot)
        guard data.count <= Self.maximumPayloadSize else { return false }

        // The identity comparison and the API publication ordering share the
        // same App Group claim through the atomic replacement below.
        let attributes = try? FileManager.default.attributesOfItem(atPath: url.path)
        if let size = (attributes?[.size] as? NSNumber)?.intValue,
           size <= Self.maximumPayloadSize,
           let existingData = try? Data(contentsOf: url),
           existingData.count <= Self.maximumPayloadSize,
           let existing = try? JSONDecoder().decode(ForecastWidgetSnapshot.self, from: existingData),
           existing.sourceIdentifier == snapshot.sourceIdentifier,
           existing.regionCode == snapshot.regionCode,
           existing.updateTime >= snapshot.updateTime {
            guard let trustedNow,
                  Double(existing.updateTime) / 1_000 > trustedNow.timeIntervalSince1970 + ForecastWidgetExpiry.maximumFutureSkew,
                  ForecastWidgetExpiry.isUsable(snapshot, at: trustedNow) else { return false }
        }

        func persist() throws -> Bool {
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true
            )
            try data.write(to: url, options: .atomic)
            return true
        }
        if let authorization { return try authorization.publish(persist) ?? false }
        return try persist()
    }
}
