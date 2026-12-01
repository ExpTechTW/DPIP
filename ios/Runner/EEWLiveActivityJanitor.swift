import ActivityKit
import Foundation
import os

/// The safety net for a missed `end` push: when the app runs, end every EEW
/// Live Activity that is still live long after its report.
///
/// The display never infers this. A stale-date only means the S wave has
/// arrived (`EEWPresentation.arrival`); an activity the server forgot to end
/// would otherwise stay live for hours, showing an old report as if it were
/// current.
///
/// Only a live activity — `.active` or `.stale` — is the janitor's: one that
/// has ended is a card the user is meant to see, because seeing it is how
/// they learn there was an earthquake (LIVE_ACTIVITY_PAYLOAD.md §9.2). It
/// stays on the Lock Screen until they clear it, or until the system does,
/// four hours after its end at most. So a card already ended or dismissed is
/// never touched, and one this ends is ended the same way the server ends
/// one: with the default dismissal, never `.immediate`.
///
/// It ends cards without being asked to, so every one it ends is logged with
/// the age that decided it: when a card a push started has ended without its
/// `end`, the log says whether this ended it.
@available(iOS 16.1, *)
enum EEWLiveActivityJanitor {
    /// How long after its origin an EEW is certainly over. Pending with the
    /// server's own end timing (LIVE_ACTIVITY_PAYLOAD.md §8-5); wide enough
    /// that a device clock a few minutes off cannot end a live event.
    static let lifetime: TimeInterval = 10 * 60

    /// How a card the janitor ends leaves: the system's default, which keeps
    /// it on the Lock Screen until the user clears it, four hours at most —
    /// the same as a card the server ends. `.immediate` would take away the
    /// one sign that there was an earthquake.
    static let dismissal: ActivityUIDismissalPolicy = .default

    /// What the janitor does with one activity.
    enum Verdict: Equatable {
        /// Ended, dismissed, not started yet, or not long over: left as it is.
        case leave
        /// Live, but its report cannot be read: its age is unknown, and the
        /// server still owns it.
        case unreadable
        /// Live long after its origin: the server's `end` never arrived.
        case end(age: TimeInterval)
    }

    /// How long before [now] the report in [state] originated; nil when this
    /// build cannot read it.
    static func age(_ state: EEWActivityAttributes.ContentState, provider: String, now: Date) -> TimeInterval? {
        guard let origin = EEWPayload(state.d, provider: provider)?.origin else { return nil }
        return now.timeIntervalSince(origin)
    }

    /// Whether [state] is long over at [now]. A report this build cannot read
    /// is left alone: its age is unknown, and the server still owns it.
    static func isExpired(_ state: EEWActivityAttributes.ContentState, provider: String, now: Date) -> Bool {
        guard let age = age(state, provider: provider, now: now) else { return false }
        return age > lifetime
    }

    /// Whether [state] is an activity the janitor may end: still live —
    /// `.active`, or `.stale` once its stale-date has passed. Not `.ended` or
    /// `.dismissed`, and not `.pending`, which has not started.
    static func isLive(_ state: ActivityState) -> Bool {
        if state == .active { return true }
        if #available(iOS 16.2, *), state == .stale { return true }
        return false
    }

    /// The janitor's verdict on an activity in [activityState] showing
    /// [content], at [now].
    static func verdict(
        _ activityState: ActivityState,
        content: EEWActivityAttributes.ContentState,
        provider: String,
        now: Date
    ) -> Verdict {
        guard isLive(activityState) else { return .leave }
        guard let age = age(content, provider: provider, now: now) else { return .unreadable }
        return age > lifetime ? .end(age: age) : .leave
    }

    @MainActor
    static func endExpired(now: Date = Date()) async {
        for activity in Activity<EEWActivityAttributes>.activities {
            let provider = activity.attributes.provider
            let name = "\(activity.id) (\(provider) \(activity.attributes.eventId))"
            switch verdict(activity.activityState, content: activity.contentState, provider: provider, now: now) {
            case .leave:
                continue
            case .unreadable:
                note("\(name): still \(activity.activityState), report unreadable, left alone")
            case .end(let age):
                note(
                    "ending \(name): still \(activity.activityState) with no end, origin \(Int(age.rounded())) s ago, "
                        + "over the \(Int(lifetime)) s lifetime; it stays on the Lock Screen until cleared")
                if #available(iOS 16.2, *) {
                    await activity.end(nil, dismissalPolicy: dismissal)
                } else {
                    await activity.end(using: nil, dismissalPolicy: dismissal)
                }
            }
        }
    }

    private static let logger = Logger(subsystem: "com.exptech.dpip.dpip", category: "EEWJanitor")

    /// To the system log (what a device check reads live) and the app's own.
    private static func note(_ message: String) {
        logger.notice("\(message, privacy: .public)")
        FileNativeLog.appGroup()?.record(level: .info, tag: "LiveActivity", message: "janitor: \(message)")
    }
}
