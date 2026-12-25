import AppIntents
import WidgetKit

@available(iOS 17.0, *)
struct RadarPlaceOptions: DynamicOptionsProvider {
    func results() async throws -> IntentItemCollection<String> {
        var choices = [IntentItem("current-location", title: "local.current")]
        for town in WidgetLocationCatalogStore().load()?.locations ?? [] {
            let title = town.administrativeAreaName + town.displayName
            choices.append(IntentItem("region:\(town.regionCode)", title: "\(title)"))
        }
        return .init(sections: [.init(items: choices)])
    }

    func defaultResult() async -> String? { "current-location" }
}

@available(iOS 17.0, *)
struct LocalRadarIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "local.title"
    @Parameter(title: "local.place", optionsProvider: RadarPlaceOptions()) var place: String?

    // String options with a static parameter default require iOS 26.
    // Seed new intents alongside defaultResult, never coalesce a cleared
    // or malformed installed choice to a request for the user's position.
    init() { place = "current-location" }
}

@available(iOS 17.0, *)
extension LocalRadarIntent {
    nonisolated static let kind = "LocalRadar"

    static func installedPlaces(_ widgets: [WidgetInfo]) -> [String]? {
        var places = [String]()
        for info in widgets where info.kind == kind {
            guard let intent = info.widgetConfigurationIntent(of: Self.self) else { return nil }
            places.append(intent.place ?? "")
        }
        return places
    }
}
