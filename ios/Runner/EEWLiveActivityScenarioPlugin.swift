import ActivityKit
import Flutter
import os
import UIKit

/// Plays the notification test page's Live Activity scenarios: the activity
/// is requested, updated and ended here, on the device, with no server and
/// no push. The Dart side (`IosLiveActivityRunner`) decides what and when.
public final class EEWLiveActivityScenarioPlugin: NSObject, FlutterPlugin {
    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(
            name: "com.exptech.dpip/live_activity_scenario", binaryMessenger: registrar.messenger())
        registrar.addMethodCallDelegate(EEWLiveActivityScenarioPlugin(), channel: channel)
        // No sweep of earlier scenarios here: one the app was killed in the
        // middle of has a fresh origin, so `EEWLiveActivityJanitor` ends it
        // once its lifetime has passed — like any card left live, ended and
        // left for the user to clear. A sweep by eventId once ended a
        // push-started card whose eventId happened to match, the moment the
        // push woke the app.
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard #available(iOS 16.1, *) else { return result(false) }
        let arguments = call.arguments as? [String: Any] ?? [:]
        let d = arguments["d"] as? String
        let eventId = arguments["eventId"] as? String
        let staleAt = (arguments["staleAt"] as? Int).map { Date(timeIntervalSince1970: TimeInterval($0) / 1000) }
        Task { @MainActor in
            let scenarios = EEWScenarioActivity.shared
            switch call.method {
            case "start":
                guard let d, let eventId, let provider = arguments["provider"] as? String else { return result(false) }
                let started = await scenarios.start(provider: provider, eventId: eventId, d: d, staleAt: staleAt)
                result(Self.response(to: started))
            case "update":
                guard let d, let eventId else { return result(false) }
                result(await scenarios.update(eventId: eventId, d: d, staleAt: staleAt))
            case "end":
                guard let d, let eventId else { return result(false) }
                // Kept as a real end keeps it unless Dart says to take it down
                // (a scenario cut short).
                await scenarios.end(eventId: eventId, d: d, keep: arguments["keep"] as? Bool ?? false)
                result(true)
            default:
                result(FlutterMethodNotImplemented)
            }
        }
    }

    /// What Dart hears about a start: true, or an error whose code says
    /// `visibility` — the app is not in front, which the test page explains
    /// — or `refused`, with the reason as its message.
    @available(iOS 16.1, *)
    static func response(to start: EEWScenarioStart) -> Any {
        switch start {
        case .started:
            return true
        case .refused(let reason):
            return FlutterError(
                code: reason == EEWScenarioStart.visibility ? "visibility" : "refused", message: reason, details: nil)
        }
    }
}

/// How starting a scenario activity went.
@available(iOS 16.1, *)
enum EEWScenarioStart: Equatable {
    case started
    /// The reason: an `ActivityAuthorizationError` case, or why this never
    /// asked the system.
    case refused(String)

    /// iOS starts a Live Activity only for an app in front; only a push
    /// starts one from the background.
    static let visibility = "visibility"
}

/// The scenario activities playing now, by eventId, and the background time
/// that lets them finish.
///
/// A scenario takes about half a minute and is usually watched on the Lock
/// Screen, so the app keeps running in the background while any of its
/// activities is up; a scenario of several quakes has several at once. When
/// iOS takes the background time back first, every one is ended at once: a
/// test earthquake must never be left on the Lock Screen. The time goes back
/// when the last one ends.
@available(iOS 16.1, *)
@MainActor
final class EEWScenarioActivity {
    static let shared = EEWScenarioActivity(driver: EEWScenarioActivityKit())

    /// Every scenario's eventId starts with this, and no real push's does.
    nonisolated static let eventIdPrefix = "test-"

    private let driver: EEWScenarioDriver
    /// The driver's handle for each scenario activity, by eventId.
    private var running: [String: String] = [:]
    private var giveBackTime: (() -> Void)?

    init(driver: EEWScenarioDriver) {
        self.driver = driver
    }

    /// The eventIds playing now.
    var eventIds: Set<String> { Set(running.keys) }

    /// Starts [eventId]'s activity; the others carry on, whether or not it
    /// starts. Another start for an eventId already playing replaces that one.
    func start(provider: String, eventId: String, d: String, staleAt: Date?) async -> EEWScenarioStart {
        guard eventId.hasPrefix(Self.eventIdPrefix) else { return .refused("not a test event") }
        guard driver.activitiesEnabled else { return .refused("switched off") }
        if let old = running.removeValue(forKey: eventId) { await driver.end(old, d: nil, keep: false) }
        // A test card counts against the limit like any other: make room
        // first, by removing the oldest ended cards, never a live one.
        await driver.makeRoom()
        switch driver.request(provider: provider, eventId: eventId, d: d, staleAt: staleAt) {
        case .success(let handle):
            running[eventId] = handle
            holdTime()
            return .started
        case .failure(let refusal):
            releaseTimeIfIdle()
            return .refused(refusal.reason)
        }
    }

    /// False once [eventId]'s activity is gone: never started, dismissed, or
    /// ended when the background time ran out.
    func update(eventId: String, d: String, staleAt: Date?) async -> Bool {
        guard let handle = running[eventId] else { return false }
        return await driver.update(handle, d: d, staleAt: staleAt)
    }

    /// Ends [eventId]'s activity showing [d]: [keep] leaves it on the Lock
    /// Screen as a real end does; otherwise it is taken down at once.
    func end(eventId: String, d: String, keep: Bool) async {
        defer { releaseTimeIfIdle() }
        guard let handle = running.removeValue(forKey: eventId) else { return }
        await driver.end(handle, d: d, keep: keep)
    }

    private func holdTime() {
        guard giveBackTime == nil else { return }
        giveBackTime = driver.holdBackgroundTime { [weak self] in
            // Out of time: take every one down, then hand the time back
            // before iOS ends the app for overstaying.
            guard let self else { return }
            let handles = Array(self.running.values)
            self.running = [:]
            for handle in handles { Task { await self.driver.end(handle, d: nil, keep: false) } }
            self.releaseTimeIfIdle()
        }
    }

    private func releaseTimeIfIdle() {
        guard running.isEmpty else { return }
        giveBackTime?()
        giveBackTime = nil
    }
}

/// What `EEWScenarioActivity` needs from the system: ActivityKit and UIKit's
/// background time in the app, a fake in tests.
@available(iOS 16.1, *)
@MainActor
protocol EEWScenarioDriver: AnyObject {
    var activitiesEnabled: Bool { get }
    /// Removes the oldest ended cards until at most four remain, so the next
    /// [request] fits in the five iOS allows (`EEWLiveActivityJanitor`).
    func makeRoom() async
    /// Requests an activity showing [d]: its handle, or why the system
    /// refused.
    func request(provider: String, eventId: String, d: String, staleAt: Date?) -> Result<String, EEWScenarioRefusal>
    /// False when the activity no longer takes updates.
    func update(_ handle: String, d: String, staleAt: Date?) async -> Bool
    /// Ends it showing [d] (the last content when nil): [keep] with the
    /// system's default dismissal, as a real end — it stays on the Lock
    /// Screen until cleared — otherwise removed at once.
    func end(_ handle: String, d: String?, keep: Bool) async
    /// Keeps the app running in the background; [expired] runs if iOS takes
    /// the time back first. Returns what gives it back.
    func holdBackgroundTime(expired: @escaping @MainActor () -> Void) -> () -> Void
}

/// Why the system refused a scenario activity.
struct EEWScenarioRefusal: Error, Equatable {
    /// An `ActivityAuthorizationError` case (`visibility`, `denied`, …), or
    /// `other`.
    let reason: String
}

/// The real thing: ActivityKit activities, handed out by their id.
@available(iOS 16.1, *)
@MainActor
final class EEWScenarioActivityKit: EEWScenarioDriver {
    private var activities: [String: Activity<EEWActivityAttributes>] = [:]

    var activitiesEnabled: Bool { ActivityAuthorizationInfo().areActivitiesEnabled }

    func makeRoom() async {
        await EEWLiveActivityJanitor.makeRoom(for: "a test-page scenario")
    }

    func request(
        provider: String, eventId: String, d: String, staleAt: Date?
    ) -> Result<String, EEWScenarioRefusal> {
        let attributes = EEWActivityAttributes(provider: provider, eventId: eventId)
        let state = EEWActivityAttributes.ContentState(d: d)
        let activity: Activity<EEWActivityAttributes>
        do {
            if #available(iOS 16.2, *) {
                activity = try Activity.request(
                    attributes: attributes, content: ActivityContent(state: state, staleDate: staleAt), pushType: nil)
            } else {
                activity = try Activity.request(attributes: attributes, contentState: state, pushType: nil)
            }
        } catch {
            let reason = Self.reason(error)
            Self.logger.error("request for \(eventId, privacy: .public) refused: \(reason, privacy: .public)")
            return .failure(EEWScenarioRefusal(reason: reason))
        }
        activities[activity.id] = activity
        return .success(activity.id)
    }

    private static let logger = Logger(subsystem: "com.exptech.dpip.dpip", category: "EEWScenario")

    /// The `ActivityAuthorizationError` case by name: `visibility` when the
    /// app is not in front.
    nonisolated static func reason(_ error: Error) -> String {
        guard let error = error as? ActivityAuthorizationError else { return "other" }
        if case .visibility = error { return EEWScenarioStart.visibility }
        return String(describing: error)
    }

    func update(_ handle: String, d: String, staleAt: Date?) async -> Bool {
        guard let activity = activities[handle], activity.activityState == .active || Self.isStale(activity.activityState)
        else { return false }
        let state = EEWActivityAttributes.ContentState(d: d)
        if #available(iOS 16.2, *) {
            await activity.update(ActivityContent(state: state, staleDate: staleAt))
        } else {
            await activity.update(using: state)
        }
        return true
    }

    func end(_ handle: String, d: String?, keep: Bool) async {
        guard let activity = activities.removeValue(forKey: handle) else { return }
        let state = d.map { EEWActivityAttributes.ContentState(d: $0) }
        let policy: ActivityUIDismissalPolicy = keep ? EEWLiveActivityJanitor.dismissal : .immediate
        if #available(iOS 16.2, *) {
            await activity.end(state.map { ActivityContent(state: $0, staleDate: nil) }, dismissalPolicy: policy)
        } else {
            await activity.end(using: state, dismissalPolicy: policy)
        }
    }

    func holdBackgroundTime(expired: @escaping @MainActor () -> Void) -> () -> Void {
        let application = UIApplication.shared
        var identifier = UIBackgroundTaskIdentifier.invalid
        let giveBack = {
            guard identifier != .invalid else { return }
            application.endBackgroundTask(identifier)
            identifier = .invalid
        }
        identifier = application.beginBackgroundTask(withName: "EEWLiveActivityScenario") {
            MainActor.assumeIsolated {
                expired()
                giveBack()
            }
        }
        return giveBack
    }

    private static func isStale(_ state: ActivityState) -> Bool {
        if #available(iOS 16.2, *) { return state == .stale }
        return false
    }
}
