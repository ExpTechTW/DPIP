import ActivityKit
import XCTest

@testable import Runner

/// The update at the S-wave arrival (`EEWArrivalScheduler`), on a fake clock
/// with fake activities: when it is scheduled, moved and dropped, what it
/// sends, and that it never keeps background time it does not use. The
/// ActivityKit types are the app's (`Runner.`): this target compiles its own
/// copy of the shared files.
@available(iOS 16.2, *)
@MainActor
final class EEWArrivalUpdaterTests: XCTestCase {
    private var clock: FakeClock!
    private var arrivals: [String: Date] = [:]
    private var hold: TimeInterval?
    private var claims: [String: [Claim]] = [:]
    private var log: [String] = []
    private var scheduler: EEWArrivalScheduler!

    private final class Claim {
        let expired: @MainActor () -> Void
        var given = false
        init(_ expired: @escaping @MainActor () -> Void) { self.expired = expired }
    }

    override func setUp() async throws {
        clock = FakeClock(Date(timeIntervalSince1970: 1_795_888_110))
        arrivals = [:]
        hold = nil
        claims = [:]
        log = []
        scheduler = EEWArrivalScheduler(
            environment: .init(
                now: { [unowned self] in clock.now },
                sleep: { [unowned self] seconds in await clock.sleep(seconds) },
                hold: { [unowned self] in hold },
                claim: { [unowned self] id, expired in
                    let claim = Claim(expired)
                    claims[id, default: []].append(claim)
                    return { claim.given = true }
                },
                arrival: { [unowned self] _, d, now in arrivals[d].flatMap { $0 > now ? $0 : nil } },
                log: { [unowned self] in log.append($0) }))
    }

    override func tearDown() async throws {
        clock.finish()
    }

    private func at(_ seconds: TimeInterval) -> Date { clock.start.addingTimeInterval(seconds) }

    /// Background time asked for and not yet given back.
    private var held: Int { claims.values.joined().filter { !$0.given }.count }

    /// At the arrival, not before, the activity is sent its current content,
    /// stamped ahead of the sender's stamps; the background time is given back.
    func testUpdatesAtTheArrival() async {
        arrivals["a"] = at(12)
        let activity = FakeActivity("1", d: "a", clock: clock)
        scheduler.refresh(activity, because: "seen")
        XCTAssertEqual(scheduler.scheduled, ["1": at(12)])
        XCTAssertEqual(held, 1)

        await clock.advance(to: at(11.9))
        XCTAssertTrue(activity.resent.isEmpty)
        await clock.advance(to: at(12))
        XCTAssertEqual(activity.resent.map(\.at), [at(12)])
        XCTAssertEqual(activity.resent.map(\.timestamp), [at(12 + EEWArrivalScheduler.timestampLead)])
        XCTAssertEqual(scheduler.scheduled, [:])
        XCTAssertEqual(held, 0)
    }

    /// One update per activity and arrival: the same arrival again changes
    /// nothing, and the update sends whatever content is current at the
    /// arrival — a broadcast may have come in between.
    func testOneUpdatePerArrivalWithTheContentThen() async {
        arrivals["a"] = at(12)
        arrivals["a, report 2"] = at(12)
        let activity = FakeActivity("1", d: "a", clock: clock)
        scheduler.refresh(activity, because: "seen")
        scheduler.refresh(activity, because: "seen again")
        activity.d = "a, report 2"
        scheduler.refresh(activity, because: "new content")
        XCTAssertEqual(held, 1)

        await clock.advance(to: at(20))
        XCTAssertEqual(activity.resent.map(\.d), ["a, report 2"])
        XCTAssertEqual(held, 0)
    }

    /// A report that moves the arrival moves the update; one with nothing to
    /// count to drops it.
    func testANewReportMovesOrDropsIt() async {
        arrivals["a"] = at(12)
        arrivals["b"] = at(15)
        let moved = FakeActivity("1", d: "a", clock: clock)
        scheduler.refresh(moved, because: "seen")
        moved.d = "b"
        scheduler.refresh(moved, because: "new content")
        XCTAssertEqual(scheduler.scheduled, ["1": at(15)])
        await clock.advance(to: at(14))
        XCTAssertTrue(moved.resent.isEmpty)
        await clock.advance(to: at(15))
        XCTAssertEqual(moved.resent.map(\.at), [at(15)])

        let cancelled = FakeActivity("2", d: "a", clock: clock)
        arrivals["a"] = at(30)
        scheduler.refresh(cancelled, because: "seen")
        cancelled.d = "cancelled"
        scheduler.refresh(cancelled, because: "new content")
        XCTAssertEqual(scheduler.scheduled, [:])
        await clock.advance(to: at(40))
        XCTAssertTrue(cancelled.resent.isEmpty)
        XCTAssertEqual(held, 0)
    }

    /// In the background, only an arrival the time left covers, less a margin
    /// for the update; in the foreground, any still ahead. One already passed
    /// is never scheduled.
    func testOnlyWhatTheAppCanStayAwakeFor() async {
        hold = 20
        arrivals["far"] = at(25)
        arrivals["near"] = at(18)
        arrivals["passed"] = at(-1)
        let far = FakeActivity("far", d: "far", clock: clock)
        let near = FakeActivity("near", d: "near", clock: clock)
        let passed = FakeActivity("passed", d: "passed", clock: clock)
        for activity in [far, near, passed] { scheduler.refresh(activity, because: "seen") }
        XCTAssertEqual(scheduler.scheduled, ["near": at(18)])
        XCTAssertEqual(held, 1)

        hold = nil
        scheduler.refresh(far, because: "foreground")
        XCTAssertEqual(scheduler.scheduled, ["near": at(18), "far": at(25)])
        await clock.advance(to: at(30))
        XCTAssertEqual(far.resent.count, 1)
        XCTAssertEqual(near.resent.count, 1)
        XCTAssertTrue(passed.resent.isEmpty)
        XCTAssertEqual(held, 0)
    }

    /// The background time runs out before the arrival: the update is given
    /// up, and 抵達 is left to the next report and the stale-date.
    func testTheBackgroundTimeRunningOutGivesItUp() async {
        hold = 28
        arrivals["a"] = at(20)
        let activity = FakeActivity("1", d: "a", clock: clock)
        scheduler.refresh(activity, because: "seen")
        claims["1"]?.last?.expired()
        XCTAssertEqual(scheduler.scheduled, [:])
        await clock.advance(to: at(25))
        XCTAssertTrue(activity.resent.isEmpty)
        XCTAssertEqual(held, 0)
    }

    /// An activity that ends, or is dismissed, before its arrival gets nothing.
    func testAnEndedActivityGetsNothing() async {
        arrivals["a"] = at(12)
        let dropped = FakeActivity("1", d: "a", clock: clock)
        scheduler.refresh(dropped, because: "seen")
        scheduler.drop("1", because: "ended")
        let gone = FakeActivity("2", d: "a", clock: clock)
        scheduler.refresh(gone, because: "seen")
        gone.isUpdatable = false
        await clock.advance(to: at(20))
        XCTAssertTrue(dropped.resent.isEmpty)
        XCTAssertTrue(gone.resent.isEmpty)
        XCTAssertEqual(held, 0)
    }

    /// The arrival is the widget's own: the same `d` with the App Group's
    /// table and position. Nothing to catch once it has passed, without the
    /// App Group's data, or for a cancellation; a final report still has one.
    func testTheArrivalIsTheWidgets() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = Runner.EEWLiveActivityStore(directory: directory)
        try store.writeTable(EEWLocalEstimateTests.packedBundledTable(), version: 1)
        try store.updateObserver { $0.fix = .init(lat: 23.98, lng: 121.61) }
        let now = Date(timeIntervalSince1970: 1_795_888_110)
        let d = "1|3|9|1795888105|22.78|121.38|臺東縣近海（測試）|6.2|20|4|5|2|5"
        let widget = try XCTUnwrap(
            Runner.EEWActivityReport(
                provider: "trem", d: d, observer: store.observer()?.point, table: store.table(), isStale: false,
                now: now))
        let arrival = try XCTUnwrap(widget.arrivalDate)
        XCTAssertGreaterThan(arrival, now)

        XCTAssertEqual(EEWArrivalScheduler.arrival(provider: "trem", d: d, now: now, store: store), arrival)
        XCTAssertNil(EEWArrivalScheduler.arrival(provider: "trem", d: d, now: arrival, store: store))
        XCTAssertNil(EEWArrivalScheduler.arrival(provider: "trem", d: d, now: now, store: nil))
        XCTAssertNil(EEWArrivalScheduler.arrival(provider: "trem", d: "1|3|4|1795888105|||||||||0", now: now, store: store))
        let final = d.replacingOccurrences(of: "1|3|9|", with: "1|4|11|")
        XCTAssertEqual(EEWArrivalScheduler.arrival(provider: "trem", d: final, now: now, store: store), arrival)
    }

    /// When there is nothing to catch, the log says which reason it was:
    /// a passed arrival and by how much, a cancellation, or what the App
    /// Group is missing — the cases a device log could not tell apart.
    func testTheLogSaysWhyThereIsNothingToCatch() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = Runner.EEWLiveActivityStore(directory: directory)
        let now = Date(timeIntervalSince1970: 1_795_888_110)
        let d = "1|3|9|1795888105|22.78|121.38|臺東縣近海（測試）|6.2|20|4|5|2|5"
        func explain(_ d: String, at now: Date) -> String {
            EEWArrivalScheduler.explain(provider: "trem", d: d, now: now, store: store)
        }

        XCTAssertEqual(explain(d, at: now), "no travel-time table, no position")
        try store.writeTable(EEWLocalEstimateTests.packedBundledTable(), version: 1)
        XCTAssertEqual(explain(d, at: now), "no position")
        try store.updateObserver { $0.fix = .init(lat: 23.98, lng: 121.61) }
        XCTAssertEqual(explain(d, at: now), "arrival still ahead")
        let arrival = try XCTUnwrap(EEWArrivalScheduler.arrival(provider: "trem", d: d, now: now, store: store))
        XCTAssertEqual(explain(d, at: arrival.addingTimeInterval(2.5)), "arrival passed 2.5 s ago")
        XCTAssertEqual(explain("1|3|4|1795888105|||||||||0", at: now), "cancelled")
        XCTAssertEqual(explain("2|3|0|1", at: now), "report unreadable")
        XCTAssertEqual(
            EEWArrivalScheduler.explain(provider: "trem", d: d, now: now, store: nil), "no App Group")
    }

    /// The update sends the content exactly as it is: the state, the
    /// stale-date (the sender's backstop, which an update without one would
    /// clear) and the relevance.
    func testTheUpdateKeepsTheCurrentContent() {
        let state = Runner.EEWActivityAttributes.ContentState(d: "1|3|9|1795888105|22.78|121.38|x|6.2|20|4|5|2|5")
        let staleDate = Date(timeIntervalSince1970: 1_795_888_124)
        let resent = EEWArrivalScheduler.resent(ActivityContent(state: state, staleDate: staleDate, relevanceScore: 50))
        XCTAssertEqual(resent.state, state)
        XCTAssertEqual(resent.staleDate, staleDate)
        XCTAssertEqual(resent.relevanceScore, 50)
        XCTAssertEqual(EEWArrivalScheduler.timestampLead, 12)
    }
}

/// A Live Activity that records what it was sent.
@MainActor
private final class FakeActivity: EEWArrivalTarget {
    let id: String
    let provider = "trem"
    var d: String
    var isUpdatable = true
    private(set) var resent: [(at: Date, timestamp: Date, d: String)] = []
    private let clock: FakeClock

    init(_ id: String, d: String, clock: FakeClock) {
        self.id = id
        self.d = d
        self.clock = clock
    }

    func resend(timestamp: Date) async {
        resent.append((clock.now, timestamp, d))
    }
}

/// Time that moves only when a test moves it; sleepers wake when it passes
/// their deadline.
@MainActor
private final class FakeClock {
    let start: Date
    private(set) var now: Date
    private var sleepers: [(deadline: Date, wake: CheckedContinuation<Void, Never>)] = []

    init(_ start: Date) {
        self.start = start
        now = start
    }

    func sleep(_ seconds: TimeInterval) async {
        let deadline = now.addingTimeInterval(seconds)
        await withCheckedContinuation { sleepers.append((deadline, $0)) }
    }

    /// Moves to [date], waking every sleeper due by then, and lets them run.
    func advance(to date: Date) async {
        for _ in 0..<5 { await Task.yield() }
        now = date
        let due = sleepers.filter { $0.deadline <= date }
        sleepers.removeAll { $0.deadline <= date }
        due.forEach { $0.wake.resume() }
        for _ in 0..<20 { await Task.yield() }
    }

    /// Wakes whoever is left, so no continuation is dropped.
    func finish() {
        sleepers.forEach { $0.wake.resume() }
        sleepers = []
    }
}
