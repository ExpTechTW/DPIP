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
/// It also keeps a slot free. iOS lets an app have five Live Activities at
/// once, and ended cards now stay until cleared, so after a few quakes the
/// next push-to-start would find no room and start nothing. So the janitor
/// keeps at most [maxCards], removing the oldest *ended* ones — never a live
/// one — with `.immediate` ([overflow]).
///
/// It ends and removes cards without being asked to, so every one is logged
/// with what decided it: when a card a push started is gone, the log says
/// whether this took it down.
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

    /// The most EEW cards kept at once: one short of the five Live Activities
    /// iOS allows an app, so a push-to-start always finds a slot.
    static let maxCards = 4

    /// One card as the cap sees it.
    struct Card: Equatable {
        let id: String
        let state: ActivityState
        /// The quake's origin from its `d`; nil when this build cannot read it.
        let origin: Date?
    }

    /// Which cards to remove so at most [maxCards] remain, in order.
    ///
    /// Every card that is not dismissed counts — live (`.active`, `.stale`,
    /// `.pending`) and ended alike — but only an ended one is ever removed:
    /// the oldest first by its quake's origin, one whose report cannot be read
    /// before any. With only live cards over the cap, nothing is removed:
    /// those are the leftover rule's alone.
    static func overflow(_ cards: [Card]) -> [String] {
        let counted = cards.filter { $0.state != .dismissed }
        let excess = counted.count - maxCards
        guard excess > 0 else { return [] }
        let ended = counted.enumerated()
            .filter { $0.element.state == .ended }
            .sorted { a, b in
                switch (a.element.origin, b.element.origin) {
                case (nil, nil): return a.offset < b.offset
                case (nil, _): return true
                case (_, nil): return false
                case let (x?, y?): return x == y ? a.offset < b.offset : x < y
                }
            }
        return ended.prefix(excess).map(\.element.id)
    }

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

    /// A run in progress: launch and becoming active can both start one.
    @MainActor private static var running = false

    /// Both rules, on every run of the app — launch, a return to the
    /// foreground, a push-to-start waking it: first the leftover rule, then
    /// the cap, which counts a card the first just ended as ended.
    @MainActor
    static func endExpired(now: Date = Date()) async {
        guard !running else { return }
        running = true
        defer { running = false }
        var justEnded = Set<String>()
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
                justEnded.insert(activity.id)
            }
        }
        await removeOverflow(justEnded: justEnded, now: now)
    }

    /// The cap ([overflow]) over the activities as they are now, with
    /// [justEnded] counted as ended whatever state they report yet.
    @MainActor
    private static func removeOverflow(justEnded: Set<String>, now: Date) async {
        let activities = Activity<EEWActivityAttributes>.activities
        let cards = activities.map { activity in
            Card(
                id: activity.id,
                state: justEnded.contains(activity.id) ? .ended : activity.activityState,
                origin: EEWPayload(activity.contentState.d, provider: activity.attributes.provider)?.origin)
        }
        for id in overflow(cards) {
            guard let activity = activities.first(where: { $0.id == id }) else { continue }
            let name = "\(activity.id) (\(activity.attributes.provider) \(activity.attributes.eventId))"
            let origin = cards.first { $0.id == id }?.origin
            let age = origin.map { "origin \(Int(now.timeIntervalSince($0).rounded())) s ago" } ?? "report unreadable"
            note(
                "removing \(name): ended, \(age); keeping at most \(maxCards) cards "
                    + "so the next push-to-start finds a slot")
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
