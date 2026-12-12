import Foundation

struct WidgetSnapshotStore: Sendable {
    let containerURL: URL?

    func loadCurrentWeatherSnapshot(
        for target: WidgetLocationTarget
    ) -> CurrentWeatherWidgetSnapshot? {
        guard let containerURL, let sourceIdentifier = target.sourceIdentifier,
              let address = CurrentWeatherSnapshotAddress(sourceIdentifier: sourceIdentifier)
        else { return nil }

        var snapshot: CurrentWeatherWidgetSnapshot?
        _ = try? CurrentWeatherSnapshotStorage(containerURL: containerURL)
            .loadObservation(for: address) { data in
                guard let decoded = try? JSONDecoder().decode(CurrentWeatherWidgetSnapshot.self, from: data),
                      target.matches(snapshot: decoded) else { return false }
                snapshot = decoded
                return true
            }
        return snapshot
    }
}
