import ActivityKit
import Flutter
import UIKit

/// Plays the notification test page's Live Activity scenarios: the activity
/// is requested, updated and ended here, on the device, with no server and
/// no push. The Dart side (`IosLiveActivityRunner`) decides what and when.
public final class EEWLiveActivityScenarioPlugin: NSObject, FlutterPlugin {
    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(
            name: "com.exptech.dpip/live_activity_scenario", binaryMessenger: registrar.messenger())
        registrar.addMethodCallDelegate(EEWLiveActivityScenarioPlugin(), channel: channel)
        // A scenario the app was killed in the middle of is still on screen.
        if #available(iOS 16.1, *) {
            Task { @MainActor in await EEWScenarioActivity.endLeftovers() }
        }
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard #available(iOS 16.1, *) else { return result(false) }
        let arguments = call.arguments as? [String: Any] ?? [:]
        let d = arguments["d"] as? String
        let staleAt = (arguments["staleAt"] as? Int).map { Date(timeIntervalSince1970: TimeInterval($0) / 1000) }
        Task { @MainActor in
            let scenario = EEWScenarioActivity.shared
            switch call.method {
            case "start":
                guard let d, let provider = arguments["provider"] as? String,
                      let eventId = arguments["eventId"] as? String else { return result(false) }
                result(await scenario.start(provider: provider, eventId: eventId, d: d, staleAt: staleAt))
            case "update":
                guard let d else { return result(false) }
                result(await scenario.update(d: d, staleAt: staleAt))
            case "end":
                guard let d else { return result(false) }
                let dismissAfter = TimeInterval(arguments["dismissAfterMs"] as? Int ?? 0) / 1000
                await scenario.end(d: d, dismissAfter: dismissAfter)
                result(true)
            default:
                result(FlutterMethodNotImplemented)
            }
        }
    }
}

/// The one scenario activity, and the background time that lets it finish.
///
/// A scenario takes about half a minute and is usually watched on the Lock
/// Screen, so the app keeps running in the background until it ends. When
/// iOS takes the background time back first, the activity is ended at once:
/// a test earthquake must never be left on the Lock Screen.
@available(iOS 16.1, *)
@MainActor
final class EEWScenarioActivity {
    static let shared = EEWScenarioActivity()

    /// Every scenario's eventId starts with this, and no real push's does.
    nonisolated static let eventIdPrefix = "test-"

    private var activity: Activity<EEWActivityAttributes>?
    private var finishBackgroundTime: (() -> Void)?

    func start(provider: String, eventId: String, d: String, staleAt: Date?) async -> Bool {
        await endNow()
        guard eventId.hasPrefix(Self.eventIdPrefix), ActivityAuthorizationInfo().areActivitiesEnabled else {
            return false
        }
        let attributes = EEWActivityAttributes(provider: provider, eventId: eventId)
        let state = EEWActivityAttributes.ContentState(d: d)
        do {
            if #available(iOS 16.2, *) {
                activity = try Activity.request(
                    attributes: attributes, content: ActivityContent(state: state, staleDate: staleAt), pushType: nil)
            } else {
                activity = try Activity.request(attributes: attributes, contentState: state, pushType: nil)
            }
        } catch {
            return false
        }
        beginBackgroundTime()
        return true
    }

    /// False once the activity is gone: dismissed, or ended when the
    /// background time ran out.
    func update(d: String, staleAt: Date?) async -> Bool {
        guard let activity, activity.activityState == .active || Self.isStale(activity.activityState) else {
            return false
        }
        let state = EEWActivityAttributes.ContentState(d: d)
        if #available(iOS 16.2, *) {
            await activity.update(ActivityContent(state: state, staleDate: staleAt))
        } else {
            await activity.update(using: state)
        }
        return true
    }

    func end(d: String, dismissAfter: TimeInterval) async {
        defer { finishBackground() }
        guard let activity else { return }
        self.activity = nil
        let state = EEWActivityAttributes.ContentState(d: d)
        let policy: ActivityUIDismissalPolicy = dismissAfter > 0
            ? .after(Date().addingTimeInterval(dismissAfter)) : .immediate
        if #available(iOS 16.2, *) {
            await activity.end(ActivityContent(state: state, staleDate: nil), dismissalPolicy: policy)
        } else {
            await activity.end(using: state, dismissalPolicy: policy)
        }
    }

    /// Ends every scenario activity left from an earlier run of the app.
    static func endLeftovers() async {
        for activity in Activity<EEWActivityAttributes>.activities
        where activity.attributes.eventId.hasPrefix(eventIdPrefix) && activity.id != shared.activity?.id {
            await Self.endImmediately(activity)
        }
    }

    private func endNow() async {
        defer { finishBackground() }
        guard let activity else { return }
        self.activity = nil
        await Self.endImmediately(activity)
    }

    private func beginBackgroundTime() {
        finishBackground()
        let application = UIApplication.shared
        var identifier = UIBackgroundTaskIdentifier.invalid
        identifier = application.beginBackgroundTask(withName: "EEWLiveActivityScenario") { [weak self] in
            // Out of time: take the activity down, then hand the time back
            // before iOS ends the app for overstaying.
            MainActor.assumeIsolated {
                let activity = self?.activity
                self?.activity = nil
                if let activity { Task { await Self.endImmediately(activity) } }
                self?.finishBackground()
            }
        }
        guard identifier != .invalid else { return }
        finishBackgroundTime = { application.endBackgroundTask(identifier) }
    }

    private func finishBackground() {
        finishBackgroundTime?()
        finishBackgroundTime = nil
    }

    private static func endImmediately(_ activity: Activity<EEWActivityAttributes>) async {
        if #available(iOS 16.2, *) {
            await activity.end(nil, dismissalPolicy: .immediate)
        } else {
            await activity.end(using: nil, dismissalPolicy: .immediate)
        }
    }

    private static func isStale(_ state: ActivityState) -> Bool {
        if #available(iOS 16.2, *) { return state == .stale }
        return false
    }
}
