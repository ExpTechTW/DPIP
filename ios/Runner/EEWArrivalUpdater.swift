import ActivityKit
import Foundation
import os
import UIKit

/// Redraws each EEW Live Activity at its S-wave arrival, from the app, so 抵達
/// replaces the countdown on time without the server
/// (notify `docs/LIVE_ACTIVITY_PAYLOAD.md` §9.6).
///
/// The widget cannot redraw itself. It is drawn when content arrives, when the
/// system marks the activity stale — no sooner than about 120 s after the last
/// content, whatever the stale-date — and when it ends. So while the app is
/// awake (a push that starts an activity wakes it in the background) this
/// sends each EEW activity its own current content again at the second its
/// arrival passes; the widget draws that with `now >= arrival`: 抵達.
///
/// This is the ActivityKit side: it finds the activities and hands them to
/// `EEWArrivalScheduler`, which decides when, and which tests drive with a
/// fake clock and fake activities.
///
/// Started from `application(_:didFinishLaunchingWithOptions:)`, before
/// Flutter, so it runs on a background wake.
@available(iOS 16.2, *)
@MainActor
final class EEWArrivalUpdater {
    static let shared = EEWArrivalUpdater()

    private lazy var scheduler = EEWArrivalScheduler(environment: .live(log: Self.note))
    private var launched = false
    private var watched: Set<String> = []

    func launch() {
        guard !launched else { return }
        launched = true
        let app = UIApplication.shared
        let activities = Activity<EEWActivityAttributes>.activities
        Self.note(
            "launch: \(Self.describe(app.applicationState)), background time "
                + "\(EEWArrivalScheduler.seconds(app.backgroundTimeRemaining)), \(activities.count) EEW activities")
        for activity in activities { watch(activity) }
        Task { [weak self] in
            for await activity in Activity<EEWActivityAttributes>.activityUpdates {
                self?.watch(activity)
            }
        }
    }

    private func watch(_ activity: Activity<EEWActivityAttributes>) {
        guard watched.insert(activity.id).inserted else { return }
        let target = EEWActivityTarget(activity)
        Self.note("watching \(activity.id) (\(activity.attributes.eventId)), \(activity.activityState)")
        scheduler.refresh(target, because: "seen")
        Task { [weak self] in
            for await _ in activity.contentUpdates {
                // An update the system applied comes back here, the arrival
                // update included: the log says whether it was taken.
                if let sent = target.resentAt {
                    target.resentAt = nil
                    Self.note("\(activity.id): content update came back \(EEWArrivalScheduler.milliseconds(Date().timeIntervalSince(sent))) after the arrival update")
                }
                self?.scheduler.refresh(target, because: "new content")
            }
        }
        Task { [weak self] in
            for await state in activity.activityStateUpdates {
                Self.note("\(activity.id) is \(state)")
                if !EEWActivityTarget.updatable(state) { self?.scheduler.drop(activity.id, because: "\(state)") }
            }
        }
    }

    private static let logger = Logger(subsystem: "com.exptech.dpip.dpip", category: "EEWArrival")

    /// To the system log (what a device check reads live) and the app's own.
    static func note(_ message: String) {
        logger.notice("\(message, privacy: .public)")
        FileNativeLog.appGroup()?.record(level: .info, tag: "LiveActivity", message: "arrival: \(message)")
    }

    private static func describe(_ state: UIApplication.State) -> String {
        switch state {
        case .active: return "active"
        case .inactive: return "inactive"
        case .background: return "background"
        @unknown default: return "unknown"
        }
    }
}

/// What the scheduler needs from a Live Activity: ActivityKit's in the app, a
/// fake in tests.
@MainActor
protocol EEWArrivalTarget: AnyObject {
    var id: String { get }
    var provider: String { get }
    /// The current content's `d`.
    var d: String { get }
    /// Active or stale: the system still takes updates.
    var isUpdatable: Bool { get }
    /// Sends the content it has now — state, stale-date, relevance — again,
    /// stamped [timestamp].
    func resend(timestamp: Date) async
}

/// An ActivityKit activity as the scheduler sees it.
@available(iOS 16.2, *)
@MainActor
final class EEWActivityTarget: EEWArrivalTarget {
    let activity: Activity<EEWActivityAttributes>
    /// When the arrival update went out, until its content comes back.
    var resentAt: Date?

    init(_ activity: Activity<EEWActivityAttributes>) {
        self.activity = activity
    }

    var id: String { activity.id }
    var provider: String { activity.attributes.provider }
    var d: String { activity.content.state.d }
    var isUpdatable: Bool { Self.updatable(activity.activityState) }

    static func updatable(_ state: ActivityState) -> Bool {
        state == .active || state == .stale
    }

    func resend(timestamp: Date) async {
        // The content current at this second: a broadcast may have come since
        // the update was scheduled. Its stale-date is the sender's backstop,
        // which an update without one would clear (§9.6).
        let current = activity.content
        let content = EEWArrivalScheduler.resent(current)
        resentAt = Date()
        if #available(iOS 17.2, *) {
            await activity.update(content, alertConfiguration: nil, timestamp: timestamp)
        } else {
            await activity.update(content)
        }
    }
}

/// When each EEW activity gets its update at the arrival: one per activity
/// and arrival, at the second it passes, while the app can stay awake.
///
/// - The arrival is the widget's own: the same `d`, the App Group's table and
///   position, the same estimate (`arrival(of:provider:now:store:)`).
/// - In the background the app stays awake on a background task, about 30 s
///   after a push wakes it — enough for the nearest, most dangerous quakes.
///   An arrival beyond what is left is not scheduled: the next report, then
///   the stale-date, draws 抵達. In the foreground there is no limit.
/// - A report that moves the arrival moves the update; one with nothing to
///   count to (cancelled, no estimate) drops it, and so does the activity
///   ending.
/// - The update is stamped [timestampLead] ahead (see there).
@available(iOS 16.2, *)
@MainActor
final class EEWArrivalScheduler {
    /// How far ahead of now the update is stamped.
    ///
    /// The system keeps an update only if its timestamp is newer, in whole
    /// seconds, than the content's — for pushes it says "Event is obsolete"
    /// otherwise (§9.7), and a local update is assumed to be held to the same
    /// rule. The sender stamps each report its own time + 10 s, so the content
    /// is usually stamped up to about 10 s ahead of now; an update stamped
    /// now would then be thrown away at exactly the arrival it is for. 12 s
    /// clears that, and a second more for two reports in one second. The cost:
    /// a broadcast sent in the 2 s after the arrival is older than this and is
    /// dropped — the next report, and any end, still apply.
    static let timestampLead: TimeInterval = 12

    /// Time kept back from the background allowance for the update itself.
    static let updateMargin: TimeInterval = 1.5

    /// The clock, the waiting, the background time and the arrival: the
    /// device's in the app, fakes in tests.
    struct Environment {
        var now: @MainActor () -> Date
        /// Waits [seconds]; returns early when the task is cancelled.
        var sleep: @MainActor (_ seconds: TimeInterval) async -> Void
        /// How long the app can still stay awake; nil in the foreground, where
        /// there is no limit.
        var hold: @MainActor () -> TimeInterval?
        /// Asks to stay awake for [id]; [expired] runs if the time runs out
        /// first. Returns what gives the time back.
        var claim: @MainActor (_ id: String, _ expired: @escaping @MainActor () -> Void) -> @MainActor () -> Void
        var arrival: @MainActor (_ provider: String, _ d: String, _ now: Date) -> Date?
        var log: @MainActor (String) -> Void
        /// Why [arrival] has nothing for this report, for the log.
        var explain: @MainActor (_ provider: String, _ d: String, _ now: Date) -> String = { _, _, _ in "no arrival" }
    }

    private struct Pending {
        let arrival: Date
        let task: Task<Void, Never>
        let giveBack: @MainActor () -> Void
    }

    private let environment: Environment
    private var pending: [String: Pending] = [:]

    init(environment: Environment) {
        self.environment = environment
    }

    /// The arrival each activity has an update pending for.
    var scheduled: [String: Date] { pending.mapValues(\.arrival) }

    /// Schedules, moves or drops the update for [target]'s current content.
    func refresh(_ target: EEWArrivalTarget, because reason: String) {
        let id = target.id
        let now = environment.now()
        // Claim the time first: what is left is then what this can count on.
        let giveBack = environment.claim(id) { [weak self] in self?.expire(id) }
        let hold = environment.hold().map { $0 - Self.updateMargin }
        let arrival = target.isUpdatable ? environment.arrival(target.provider, target.d, now) : nil
        let lead = arrival?.timeIntervalSince(now)
        guard let arrival, let lead, lead > 0, lead <= hold ?? .infinity else {
            giveBack()
            if pending[id] != nil {
                cancel(id)
                environment.log("\(id): \(reason), nothing to catch now: update dropped")
            } else if let lead {
                environment.log(
                    "\(id): \(reason), arrival \(Self.seconds(lead)) away, past the \(Self.seconds(hold ?? .infinity)) "
                        + "the app can stay awake: not scheduled")
            } else {
                let why = target.isUpdatable ? environment.explain(target.provider, target.d, now) : "not active"
                environment.log("\(id): \(reason), nothing to count to: \(why)")
            }
            return
        }
        if pending[id]?.arrival == arrival {
            giveBack()
            return
        }
        cancel(id)
        let task = Task { [weak self, environment] in
            await environment.sleep(lead)
            guard !Task.isCancelled else { return }
            await self?.fire(target, arrival: arrival)
        }
        pending[id] = Pending(arrival: arrival, task: task, giveBack: giveBack)
        environment.log(
            "\(id): \(reason), update scheduled \(Self.seconds(lead)) from now, "
                + "\(Self.seconds(hold ?? .infinity)) of background time")
    }

    /// The activity ended or was dismissed.
    func drop(_ id: String, because reason: String) {
        guard pending[id] != nil else { return }
        cancel(id)
        environment.log("\(id): \(reason), update dropped")
    }

    private func fire(_ target: EEWArrivalTarget, arrival: Date) async {
        let id = target.id
        guard let mine = pending[id], mine.arrival == arrival else { return }
        pending[id] = nil
        defer { mine.giveBack() }
        guard target.isUpdatable else {
            environment.log("\(id): arrival passed, but it no longer takes updates")
            return
        }
        let now = environment.now()
        environment.log("\(id): arrival passed \(Self.milliseconds(now.timeIntervalSince(arrival))) ago, updating")
        await target.resend(timestamp: now.addingTimeInterval(Self.timestampLead))
        environment.log("\(id): updated \(Self.milliseconds(environment.now().timeIntervalSince(arrival))) after the arrival")
    }

    /// The background time ran out before the arrival.
    private func expire(_ id: String) {
        guard pending[id] != nil else { return }
        cancel(id)
        environment.log("\(id): background time ran out before the arrival")
    }

    private func cancel(_ id: String) {
        guard let old = pending.removeValue(forKey: id) else { return }
        old.task.cancel()
        old.giveBack()
    }

    /// The content to send again: exactly what it is.
    nonisolated static func resent(
        _ current: ActivityContent<EEWActivityAttributes.ContentState>
    ) -> ActivityContent<EEWActivityAttributes.ContentState> {
        ActivityContent(state: current.state, staleDate: current.staleDate, relevanceScore: current.relevanceScore)
    }

    /// When [d]'s S wave reaches the stored position, as the widget computes
    /// it, if it is still to come; nil when there is nothing to count to.
    nonisolated static func arrival(
        provider: String, d: String, now: Date, store: EEWLiveActivityStore? = EEWLiveActivityStore()
    ) -> Date? {
        guard let report = EEWActivityReport(
            provider: provider, d: d, observer: store?.observer()?.point, table: store?.table(),
            isStale: false, now: now)
        else { return nil }
        return EEWPresentation.pendingArrival(report.arrival)
    }

    /// Why [d] has no arrival to catch at [now], read the way [arrival] reads
    /// it: passed (and how long ago), cancelled, or — with no arrival at all —
    /// what the App Group is missing, if anything.
    nonisolated static func explain(
        provider: String, d: String, now: Date, store: EEWLiveActivityStore? = EEWLiveActivityStore()
    ) -> String {
        guard let store else { return "no App Group" }
        let table = store.table()
        let point = store.observer()?.point
        guard let report = EEWActivityReport(
            provider: provider, d: d, observer: point, table: table, isStale: false, now: now)
        else { return "report unreadable" }
        switch report.arrival {
        case .cancelled:
            return "cancelled"
        case .arrived:
            guard let date = report.arrivalDate else { return "arrival passed" }
            return "arrival passed \(seconds(now.timeIntervalSince(date))) ago"
        case .countdown, .expected:
            return "arrival still ahead"
        case .unavailable:
            let missing = [table == nil ? "no travel-time table" : nil, point == nil ? "no position" : nil]
                .compactMap { $0 }
            return missing.isEmpty ? "no arrival in the report (no source parameters)" : missing.joined(separator: ", ")
        }
    }

    nonisolated static func seconds(_ interval: TimeInterval) -> String {
        interval > 1e6 ? "unlimited" : String(format: "%.1f s", interval)
    }

    nonisolated static func milliseconds(_ interval: TimeInterval) -> String {
        String(format: "%.0f ms", interval * 1000)
    }
}

@available(iOS 16.2, *)
extension EEWArrivalScheduler.Environment {
    /// The device: the wall clock (the widget compares the same one), real
    /// waiting, UIKit's background time.
    @MainActor
    static func live(log: @escaping @MainActor (String) -> Void) -> Self {
        Self(
            // wall-clock: the widget draws 抵達 when the device clock reaches
            // the arrival, so the update is timed on that clock.
            now: { Date() },
            sleep: { seconds in
                if seconds > 0 { try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000)) }
            },
            hold: {
                let app = UIApplication.shared
                return app.applicationState == .background ? app.backgroundTimeRemaining : nil
            },
            claim: { id, expired in
                let app = UIApplication.shared
                var identifier = UIBackgroundTaskIdentifier.invalid
                let giveBack = {
                    guard identifier != .invalid else { return }
                    app.endBackgroundTask(identifier)
                    identifier = .invalid
                }
                identifier = app.beginBackgroundTask(withName: "EEW arrival \(id)") {
                    MainActor.assumeIsolated {
                        expired()
                        giveBack()
                    }
                }
                return giveBack
            },
            arrival: { provider, d, now in EEWArrivalScheduler.arrival(provider: provider, d: d, now: now) },
            log: log,
            explain: { provider, d, now in EEWArrivalScheduler.explain(provider: provider, d: d, now: now) })
    }
}
