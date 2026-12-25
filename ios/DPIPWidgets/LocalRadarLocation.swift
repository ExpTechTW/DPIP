import CoreGraphics
import CoreLocation
import WidgetKit
import Foundation

/// One location request has a lifetime independent of the installed
/// configuration. A delayed A cannot publish over B or a later A.
struct RadarFix: Sendable {
    let token: UUID
    let source: LocalRadarSource
    let allowed: @Sendable () -> Bool

    func matches(_ state: WeatherPublicationFence.State, owner: LocalRadarLease) -> Bool {
        owner.isCurrent && owner.valid(in: state) && state.radarRequest == token
            && state.radarSlot == owner.slot && allowed()
    }
}

extension RadarPosition {
    func viewport(_ family: LocalRadarViewport.Family, width: Int, height: Int) -> LocalRadarViewport? {
        switch self {
        case let .gps(point):
            return .init(gps: point, family: family, width: width, height: height)
        case let .township(town):
            return .init(township: town, fallback: true, family: family, width: width, height: height)
        }
    }

}

/// Core Location creates the manager on the main run loop. Retain it for
/// permission checks only. The one-shot client owns all location updates.
final class RadarPermission: NSObject, CLLocationManagerDelegate, @unchecked Sendable {
    private let manager: CLLocationManager
    private let store: LocalRadarStore

    @MainActor init(store: LocalRadarStore) {
        self.store = store
        manager = CLLocationManager()
        super.init()
        manager.delegate = self
    }

    func permits(precise: Bool = false) -> Bool {
        WidgetLocationAuthorization(manager.authorizationStatus).permitsLocationRequest
            && manager.isAuthorizedForWidgetUpdates && (!precise || manager.accuracyAuthorization == .fullAccuracy)
    }

    // Called only when the app or widget lacks permission. Before the
    // first app request there may be no Location option in Settings.
    static func recovery(for status: WidgetLocationAuthorization) -> RadarAvailability {
        status == .notDetermined ? .needsAuthorization : .revoked
    }

    var recoveryState: RadarAvailability {
        Self.recovery(for: WidgetLocationAuthorization(manager.authorizationStatus))
    }

    func update() throws -> Bool {
        let allowed = permits()
        let fence = WeatherPublicationFence(containerURL: store.containerURL)
        try fence.updateRadarAuthorization(allowed: allowed, precise: manager.accuracyAuthorization == .fullAccuracy)
        return allowed
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let fence = WeatherPublicationFence(containerURL: store.containerURL)
        let changed = try? fence.updateRadarAuthorization(
            allowed: permits(), precise: manager.accuracyAuthorization == .fullAccuracy)
        if changed == true { WidgetCenter.shared.reloadTimelines(ofKind: "LocalRadar") }
    }
}
