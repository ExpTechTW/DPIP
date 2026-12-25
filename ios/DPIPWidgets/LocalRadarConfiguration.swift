import AppIntents
import Foundation
import WidgetKit

/// WidgetInfo.id is the value itself. Count equal (family, target) pairs
/// and number identical occurrences. Never depend on WidgetCenter ordering.
struct RadarInstallation: Hashable, Sendable {
    let identifier: String
    let family: Int

    func identity(_ occurrence: Int = 0) -> UUID? {
        guard (0..<64).contains(occurrence), (0..<256).contains(family),
              let address = CurrentWeatherSnapshotAddress(sourceIdentifier: identifier) else { return nil }
        let code: Int
        switch address {
        case .currentLocation: code = 1000
        case .saved(let region): guard let value = Int(region) else { return nil }; code = value
        }
        return UUID(uuidString: String(format: "D91D0000-0000-4000-8000-%04X%04X%04X", code, family, occurrence))
    }

    static func targets(_ installed: [Self]) -> [UUID: WidgetLocationTarget] {
        var result = [UUID: WidgetLocationTarget]()
        var counts = [Self: Int]()
        for item in installed {
            let index = counts[item, default: 0]
            counts[item] = index + 1
            if let key = item.identity(index) { result[key] = .init(identifier: item.identifier) }
        }
        return result
    }
}

@available(iOS 17.0, *)
actor LocalRadarInventory {
    struct Owners: Sendable {
        let installed: Set<UUID>
        let leases: [UUID: LocalRadarLease]
    }
    let store: LocalRadarStore
    let permission: RadarPermission
    private var pending: Task<Owners, Error>?

    init(store: LocalRadarStore, permission: RadarPermission) {
        self.store = store
        self.permission = permission
    }

    static func installed() async throws -> [RadarInstallation] {
        let infos = try await withCheckedThrowingContinuation { continuation in
            WidgetCenter.shared.getCurrentConfigurations { continuation.resume(with: $0) }
        }
        return try infos.filter { $0.kind == LocalRadarWidget.kind }.map { info in
            guard let intent = info.widgetConfigurationIntent(of: LocalRadarIntent.self)
            else { throw RefreshError.obsolete }
            return RadarInstallation(identifier: intent.place ?? "", family: info.family.rawValue)
        }
    }

    // The only source of grants is a successful, complete WidgetCenter
    // inventory. A timeline request, gallery sample or catalog cannot add one.
    func synchronize() async throws -> Owners {
        if let pending { return try await pending.value }
        let query = Task<Owners, Error> {
            let ticket = try store.beginInventory()
            let installed = try await Self.installed()
            let authorized = try permission.update()
            let targets = RadarInstallation.targets(installed)
            let leases = try store.reconcile(targets, currentAuthorized: authorized, ticket: ticket)
            return Owners(installed: Set(targets.keys), leases: leases)
        }
        pending = query
        defer { pending = nil }
        return try await query.value
    }
}
