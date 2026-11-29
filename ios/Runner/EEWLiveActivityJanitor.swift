import ActivityKit
import Foundation
import os

/// The safety net for a missed `end` push: when the app runs, end every EEW
/// Live Activity whose report is long over.
///
/// The display never infers this. A stale-date only means the S wave has
/// arrived (`EEWPresentation.arrival`); an activity the server forgot to end
/// would otherwise stay on the Lock Screen for hours, showing an old report as
/// if it were current.
///
/// It ends cards without being asked to, so every one it ends is logged with
/// the age that decided it: when a card a push started is gone, the log says
/// whether this took it down.
@available(iOS 16.1, *)
enum EEWLiveActivityJanitor {
    /// How long after its origin an EEW is certainly over. Pending with the
    /// server's own end/dismissal timing (LIVE_ACTIVITY_PAYLOAD.md §8-5); wide
    /// enough that a device clock a few minutes off cannot end a live event.
    static let lifetime: TimeInterval = 10 * 60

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

    @MainActor
    static func endExpired(now: Date = Date()) async {
        for activity in Activity<EEWActivityAttributes>.activities {
            let provider = activity.attributes.provider
            let name = "\(activity.id) (\(provider) \(activity.attributes.eventId))"
            guard let age = age(activity.contentState, provider: provider, now: now) else {
                note("\(name): report unreadable, left alone")
                continue
            }
            guard age > lifetime else { continue }
            note("ending \(name): origin \(Int(age.rounded())) s ago, over the \(Int(lifetime)) s lifetime")
            if #available(iOS 16.2, *) {
                await activity.end(nil, dismissalPolicy: .immediate)
            } else {
                await activity.end(using: nil, dismissalPolicy: .immediate)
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
