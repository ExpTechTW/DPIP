/// Scripted earthquakes for the notification test page: each plays a Live
/// Activity (iOS) or Live Update (Android) end to end on the device — start,
/// later reports, arrival, end — with no server and no push.
///
/// Platform-agnostic: the reports are the push format's own strings
/// (notify-server-go `docs/LIVE_ACTIVITY_PAYLOAD.md` §2), built from the
/// shared vectors in `test/fixtures/live_activity/payload_vectors.json`, so a
/// scenario exercises the same parser and display rules a real push does. A
/// platform supplies only a [LiveActivityRunner]
/// (`live_activity_scenario_player.dart`).
library;

import 'package:dpip/core/models/lat_lng.dart';
import 'package:dpip/features/earthquake/domain/eew/eew.dart';
import 'package:dpip/features/earthquake/domain/eew/eew_local_estimate.dart';
import 'package:dpip/features/earthquake/domain/eew/seismic_travel_time.dart';

/// Which of the two push formats a scenario speaks; the activity's
/// `provider`.
enum LiveActivitySource {
  cwa,
  trem;

  /// The wire value of `provider`.
  String get provider => name;
}

/// The scenarios, in the order the page lists them.
enum LiveActivityScenarioId {
  cwaReports,
  cwaUpgrade,
  tremPrecision,
  tremLocalOverride,
  tremNoSource,
  tremFinal,
  tremCancel,
  tremTwoQuakes,
}

/// How a scenario finishes.
enum LiveActivityEnding {
  /// The reports, then the S wave arrives, then the activity ends.
  arrival,

  /// The last report — the final one, an update like any other — comes after
  /// the S wave has arrived; the end comes after it.
  finalAfterArrival,

  /// The last report is the cancellation, sent as the end itself (`e`), at
  /// once; no arrival.
  cancel,

  /// Two earthquakes from the same source in this township at once (§9.5):
  /// [LiveActivityScenario.reports] is each one's report. The first starts
  /// alone (no 「1/2」); a moment later, while the app is still in front,
  /// the second starts as 2/2 and the first becomes 1/2; the first reaches
  /// its arrival and ends, and the second, now the only one, becomes plain
  /// again (1/1) and runs to its own arrival.
  twoQuakes,
}

/// One scripted earthquake, or two ([LiveActivityEnding.twoQuakes]). [reports]
/// are §2 strings with `{origin}` in the origin field; the plan fills in the
/// time and marks the epicentre as a test.
final class LiveActivityScenario {
  const LiveActivityScenario({
    required this.id,
    required this.source,
    required this.reports,
    this.ending = LiveActivityEnding.arrival,
  });

  final LiveActivityScenarioId id;
  final LiveActivitySource source;
  final List<String> reports;
  final LiveActivityEnding ending;
}

/// Appended to every scenario epicentre: this page is reachable by any user,
/// and a test must never be mistaken for a real earthquake. Real pushes carry
/// no marker.
const liveActivityTestMarker = '（測試）';

/// The origin placeholder in a scenario report.
const liveActivityOriginField = '{origin}';

/// The scenarios. Every one of the shared vectors appears in one
/// of them (`live_activity_scenarios_test.dart` checks).
const liveActivityScenarios = <LiveActivityScenario>[
  // CWA 地震速報, two reports.
  LiveActivityScenario(
    id: LiveActivityScenarioId.cwaReports,
    source: LiveActivitySource.cwa,
    reports: [
      '1|1|0|{origin}|23.95|121.71|花蓮縣近海|5.9|10|4',
      '1|2|0|{origin}|23.95|121.71|花蓮縣近海|6.1|10|4',
    ],
  ),
  // CWA upgraded to 緊急地震速報: alert 0, then the shared CWA vector
  // (alert 1, 5弱), then 6弱.
  LiveActivityScenario(
    id: LiveActivityScenarioId.cwaUpgrade,
    source: LiveActivitySource.cwa,
    reports: [
      '1|1|0|{origin}|23.95|121.71|花蓮縣近海|6.2|10|4',
      '1|2|1|{origin}|23.95|121.71|花蓮縣近海|6.6|10|5',
      '1|3|1|{origin}|23.95|121.71|花蓮縣近海|6.9|10|7',
    ],
  ),
  // TREM 精度低 (max estimate —, note ⑦), then 精度可用.
  LiveActivityScenario(
    id: LiveActivityScenarioId.tremPrecision,
    source: LiveActivitySource.trem,
    reports: [
      '1|1|0|{origin}|23.95|121.71|花蓮縣近海|4.6|10|1|||0',
      '1|3|0|{origin}|23.95|121.71|花蓮縣近海|5.8|20|4|4||0',
    ],
  ),
  // TREM: the township's live data above the estimate — ring, note ④.
  LiveActivityScenario(
    id: LiveActivityScenarioId.tremLocalOverride,
    source: LiveActivitySource.trem,
    reports: ['1|3|9|{origin}|22.78|121.38|臺東縣近海|6.2|20|4|5|2|5'],
  ),
  // TREM 假定震源 (未提供), then a report with source parameters.
  LiveActivityScenario(
    id: LiveActivityScenarioId.tremNoSource,
    source: LiveActivitySource.trem,
    reports: [
      '1|1|8|{origin}|23.99|121.60|花蓮縣|1.0|10|2|3||3',
      '1|2|8|{origin}|23.99|121.60|花蓮縣近海|5.4|15|3|4||3',
    ],
  ),
  // TREM 6弱 or above (note ②), then #6(最終) (note ①) after the arrival.
  LiveActivityScenario(
    id: LiveActivityScenarioId.tremFinal,
    source: LiveActivitySource.trem,
    reports: [
      '1|4|1|{origin}|23.85|121.62|花蓮縣壽豐鄉近海|7.1|15|4|8|2|0',
      '1|6|3|{origin}|23.85|121.62|花蓮縣壽豐鄉近海|7.1|15|4|8|2|0',
    ],
    ending: LiveActivityEnding.finalAfterArrival,
  ),
  // TREM max estimate 0 (「0級」), then its cancellation.
  LiveActivityScenario(
    id: LiveActivityScenarioId.tremCancel,
    source: LiveActivitySource.trem,
    reports: [
      '1|2|0|{origin}|24.50|121.90|宜蘭縣外海|4.0|30|3|0||0',
      '1|2|4|{origin}|||||||||0',
    ],
    ending: LiveActivityEnding.cancel,
  ),
  // Two TREM quakes in this township at once, §9.5: 臺東縣近海 alone, then
  // 花蓮縣近海 as 2/2 and 臺東 as 1/2, then 臺東 ends and 花蓮 is alone
  // again. Each is its own activity; the plan adds 序號|同時數.
  LiveActivityScenario(
    id: LiveActivityScenarioId.tremTwoQuakes,
    source: LiveActivitySource.trem,
    reports: [
      '1|3|9|{origin}|22.78|121.38|臺東縣近海|6.2|20|4|5|2|5',
      '1|3|0|{origin}|23.95|121.71|花蓮縣近海|5.8|20|4|4||0',
    ],
    ending: LiveActivityEnding.twoQuakes,
  ),
];

/// What a runner is asked to do, and when.
enum LiveActivityActionKind { start, update, end }

final class LiveActivityAction {
  const LiveActivityAction({
    required this.at,
    required this.kind,
    required this.eventId,
    required this.d,
    this.staleAt,
  });

  /// After the scenario starts.
  final Duration at;
  final LiveActivityActionKind kind;

  /// The activity it acts on: one per earthquake in the scenario.
  final String eventId;

  /// The §2 string the activity shows from this action on.
  final String d;

  /// When the content goes stale — the server's arrival signal (§4). An
  /// arrival action is stale from its own time on.
  final DateTime? staleAt;
}

/// A scenario with its times filled in.
final class LiveActivityPlan {
  const LiveActivityPlan({
    required this.id,
    required this.source,
    required this.actions,
  });

  final LiveActivityScenarioId id;
  final LiveActivitySource source;
  final List<LiveActivityAction> actions;

  /// The activities it plays, one per earthquake, in the order they start.
  List<String> get eventIds => [
    for (final action in actions)
      if (action.kind == LiveActivityActionKind.start) action.eventId,
  ];

  /// From the start to the last end. The cards stay after it, ended, as a
  /// real event's do.
  Duration get duration => actions.last.at;
}

/// Every activity a scenario starts, it starts within this long of the tap
/// that plays it: iOS starts a Live Activity only for an app in front
/// (`Activity.request` from the background fails with `visibility`; only a
/// push can start one there), and the user leaves for the Lock Screen soon
/// after tapping. Updates and ends work from the background.
const liveActivityForegroundWindow = Duration(seconds: 2);

/// Time between two reports of a scenario.
const _reportGap = Duration(seconds: 6);

/// How long the countdown runs, from the report the arrival is computed for.
const _countdown = Duration(seconds: 15);

/// How far back the origin is when there is no arrival to fit.
const _lead = Duration(seconds: 3);

/// How long after an activity's last push its end (`e`) comes: the server's
/// 250 s (240 s for CWA), compressed so a test is over in half a minute.
const _settle = Duration(seconds: 5);

/// How long after the S wave reaches the township the server's arrival
/// redraw comes, and so every start and update's stale-date (§9.8 rule 1).
const _arrivalRedraw = Duration(seconds: 2);

/// Fills in [scenario]'s times for an activity starting [now], on the device
/// clock the widget will count against.
///
/// [observer] must be the position the widget estimates for — the one stored
/// for it, not what the app would resolve now — or the widget counts down to
/// a different arrival. The origin is set so the S wave reaches it, by the
/// app's usual `estimateLocalShaking` with [table], [_countdown] after the
/// first report with source parameters appears: the countdown starts at
/// 14–15 seconds wherever the observer is, and 抵達 is seen. Near the
/// epicentre that puts the origin a few seconds after [now]. Without an
/// observer there is no arrival to compute; the origin is [_lead] back and
/// the arrival action marks the content stale, the way the server's
/// stale-date does.
LiveActivityPlan planLiveActivityScenario(
  LiveActivityScenario scenario, {
  required DateTime now,
  LatLng? observer,
  SeismicTravelTimeTable? table,
}) {
  if (scenario.ending == LiveActivityEnding.twoQuakes) {
    return _planTwoQuakes(scenario, now: now, observer: observer, table: table);
  }
  final reports = scenario.reports;
  final arrivalReport = reports.indexWhere(_hasSource);
  final (:originSeconds, :arrival, :arrivalAt) = _timing(
    arrivalReport < 0 ? null : reports[arrivalReport],
    countdownEnds:
        _reportGap * (arrivalReport < 0 ? 0 : arrivalReport) + _countdown,
    now: now,
    observer: observer,
    table: table,
  );

  String fill(String template) =>
      _mark(template.replaceFirst(liveActivityOriginField, '$originSeconds'));

  final eventId = _eventId(scenario, now);
  // Every start and update carries the server's stale-date: the arrival
  // redraw's instant, 2 s after the S wave; none without an arrival.
  final staleAt = arrival?.add(_arrivalRedraw);
  final cancelled = scenario.ending == LiveActivityEnding.cancel;
  final finalLast =
      scenario.ending == LiveActivityEnding.finalAfterArrival &&
      reports.length > 1;
  final last = reports.length - 1;
  final actions = <LiveActivityAction>[];
  void push(
    Duration at,
    LiveActivityActionKind kind,
    String d,
    DateTime? stale,
  ) => actions.add(
    LiveActivityAction(
      at: at,
      kind: kind,
      eventId: eventId,
      d: d,
      staleAt: stale,
    ),
  );

  // The reports before any final one, a gap apart. A cancellation is the
  // end itself: the server sends it as `e`, at once.
  final ordinary = finalLast ? last - 1 : last;
  for (var i = 0; i <= ordinary; i++) {
    final kind = i == 0
        ? LiveActivityActionKind.start
        : cancelled && i == last
        ? LiveActivityActionKind.end
        : LiveActivityActionKind.update;
    push(_reportGap * i, kind, fill(reports[i]), staleAt);
  }
  if (cancelled) {
    return LiveActivityPlan(
      id: scenario.id,
      source: scenario.source,
      actions: actions,
    );
  }

  // The arrival redraw: the server's, 2 s after the S wave reaches the
  // township — or, with no arrival to compute, once the reports have been
  // read, stale from then on so 抵達 shows either way. The same content.
  final earliest = actions.last.at + const Duration(seconds: 2);
  var redrawAt = arrivalAt == null
      ? actions.last.at + _settle
      : arrivalAt + _arrivalRedraw;
  if (redrawAt < earliest) redrawAt = earliest;
  final redrawStale = staleAt ?? now.add(redrawAt);
  push(redrawAt, LiveActivityActionKind.update, actions.last.d, redrawStale);

  // A final report is an update like any other, after the arrival.
  if (finalLast) {
    push(
      redrawAt + const Duration(seconds: 2),
      LiveActivityActionKind.update,
      fill(reports[last]),
      redrawStale,
    );
  }

  // The end, `e`, after the last push: its content, as a real end carries.
  push(
    actions.last.at + _settle,
    LiveActivityActionKind.end,
    actions.last.d,
    redrawStale,
  );

  return LiveActivityPlan(
    id: scenario.id,
    source: scenario.source,
    actions: actions,
  );
}

/// When one earthquake happened and its S wave arrives, for a countdown that
/// ends [countdownEnds] after the scenario starts: the origin (unix seconds)
/// is set so the S wave reaches [observer] then, by the app's own estimate
/// from [template] — the report with source parameters, or null when there
/// is none. Without an observer or source there is no arrival, and the
/// origin is [_lead] back.
({int originSeconds, DateTime? arrival, Duration? arrivalAt}) _timing(
  String? template, {
  required Duration countdownEnds,
  required DateTime now,
  LatLng? observer,
  SeismicTravelTimeTable? table,
}) {
  final travel = template == null || observer == null
      ? null
      : _travelTime(template, observer, table);
  // Whole seconds, rounded down: the arrival is then up to a second before
  // the countdown's planned end, never after it.
  final originSeconds =
      (travel == null ? now.subtract(_lead) : now.add(countdownEnds - travel))
          .millisecondsSinceEpoch ~/
      Duration.millisecondsPerSecond;
  final origin = DateTime.fromMillisecondsSinceEpoch(
    originSeconds * Duration.millisecondsPerSecond,
    isUtc: true,
  );
  final arrival = travel == null ? null : origin.add(travel);
  return (
    originSeconds: originSeconds,
    arrival: arrival,
    // When the S wave arrives, after the scenario starts (never before it).
    arrivalAt: arrival == null ? null : _notNegative(arrival.difference(now)),
  );
}

/// [LiveActivityEnding.twoQuakes], §9.5, one activity per quake:
///
/// | at | first quake | second quake |
/// |---|---|---|
/// | 0 s | starts, alone | |
/// | 1.5 s | 1/2 | starts, 2/2 |
/// | its arrival + 2 s (14 s) | 抵達 (the server's redraw) | |
/// | 3 s later | ends | 1/1, alone again |
/// | its arrival + 2 s (20.5 s) | | 抵達 |
/// | 5 s later | | ends |
///
/// Both start inside [liveActivityForegroundWindow]; after that everything
/// is an update or an end. Each countdown starts at 12–17 s.
LiveActivityPlan _planTwoQuakes(
  LiveActivityScenario scenario, {
  required DateTime now,
  LatLng? observer,
  SeismicTravelTimeTable? table,
}) {
  final [firstReport, secondReport] = scenario.reports;
  const secondAt = Duration(milliseconds: 1500);
  // The first arrives early enough to end before the second arrives.
  const firstCountdown = Duration(seconds: 12);
  const secondCountdown = Duration(seconds: 17);
  const firstLingers = Duration(seconds: 3);
  final first = _timing(
    firstReport,
    countdownEnds: firstCountdown,
    now: now,
    observer: observer,
    table: table,
  );
  final second = _timing(
    secondReport,
    countdownEnds: secondAt + secondCountdown,
    now: now,
    observer: observer,
    table: table,
  );
  final firstId = _eventId(scenario, now, 'a');
  final secondId = _eventId(scenario, now, 'b');
  // 序號|同時數 after the report's own fields (§2).
  String firstD(int index, int count) => _mark(
    '${firstReport.replaceFirst(liveActivityOriginField, '${first.originSeconds}')}'
    '|$index|$count',
  );
  String secondD(int index, int count) => _mark(
    '${secondReport.replaceFirst(liveActivityOriginField, '${second.originSeconds}')}'
    '|$index|$count',
  );
  // Each arrival redraw comes 2 s after the S wave, as the server's does;
  // without an observer there is no arrival to compute, and it comes when
  // the countdown would have ended, stale from then on.
  var firstArrivalAt = (first.arrivalAt ?? firstCountdown) + _arrivalRedraw;
  if (firstArrivalAt < secondAt) firstArrivalAt = secondAt;
  final firstEndAt = firstArrivalAt + firstLingers;
  var secondArrivalAt =
      (second.arrivalAt ?? secondAt + secondCountdown) + _arrivalRedraw;
  if (secondArrivalAt < firstEndAt) secondArrivalAt = firstEndAt;
  final secondEndAt = secondArrivalAt + _settle;
  final firstStale = first.arrival?.add(_arrivalRedraw);
  final secondStale = second.arrival?.add(_arrivalRedraw);

  LiveActivityAction step(
    Duration at,
    LiveActivityActionKind kind,
    String eventId,
    String d,
    DateTime? staleAt,
  ) => LiveActivityAction(
    at: at,
    kind: kind,
    eventId: eventId,
    d: d,
    staleAt: staleAt,
  );
  const start = LiveActivityActionKind.start;
  const update = LiveActivityActionKind.update;
  const end = LiveActivityActionKind.end;
  return LiveActivityPlan(
    id: scenario.id,
    source: scenario.source,
    actions: [
      step(Duration.zero, start, firstId, firstD(1, 1), firstStale),
      step(secondAt, start, secondId, secondD(2, 2), secondStale),
      step(secondAt, update, firstId, firstD(1, 2), firstStale),
      step(
        firstArrivalAt,
        update,
        firstId,
        firstD(1, 2),
        now.add(firstArrivalAt),
      ),
      step(firstEndAt, end, firstId, firstD(1, 2), now.add(firstArrivalAt)),
      step(firstEndAt, update, secondId, secondD(1, 1), secondStale),
      step(
        secondArrivalAt,
        update,
        secondId,
        secondD(1, 1),
        now.add(secondArrivalAt),
      ),
      step(secondEndAt, end, secondId, secondD(1, 1), now.add(secondArrivalAt)),
    ],
  );
}

/// A scenario earthquake's eventId: `test-` (the guard every platform keeps,
/// so a test can never touch a real activity), the scenario, the start time,
/// and [quake] when the scenario has more than one.
String _eventId(LiveActivityScenario scenario, DateTime now, [String? quake]) =>
    'test-${scenario.id.name}-${now.millisecondsSinceEpoch}'
    '${quake == null ? '' : '-$quake'}';

List<String> _fields(String d) => d.split('|');

/// A report with source parameters: an epicentre, a magnitude that is not
/// TREM's 1.0 placeholder, and a depth.
bool _hasSource(String template) {
  final fields = _fields(template);
  if (fields.length < 9) return false;
  return fields[4].isNotEmpty &&
      fields[5].isNotEmpty &&
      fields[8].isNotEmpty &&
      fields[7].isNotEmpty &&
      double.tryParse(fields[7]) != 1.0;
}

/// The S-wave travel time to [observer], the app's own estimate.
Duration? _travelTime(
  String template,
  LatLng observer,
  SeismicTravelTimeTable? table,
) {
  final fields = _fields(template);
  final lat = double.tryParse(fields[4]);
  final lng = double.tryParse(fields[5]);
  final magnitude = double.tryParse(fields[7]);
  final depth = double.tryParse(fields[8]);
  if (lat == null || lng == null || magnitude == null || depth == null) {
    return null;
  }
  final estimate = estimateLocalShaking(
    Eew(
      agency: 'test',
      id: 'test',
      serial: 1,
      status: 0,
      isFinal: false,
      info: EewInfo(
        time: 0,
        longitude: lng,
        latitude: lat,
        depth: depth,
        magnitude: magnitude,
        location: '',
        max: 0,
      ),
    ),
    observer,
    table: table,
  );
  return estimate.sArrival;
}

/// The epicentre with [liveActivityTestMarker]; an empty one stays empty.
String _mark(String d) {
  final fields = _fields(d);
  if (fields.length > 6 && fields[6].isNotEmpty) {
    fields[6] = '${fields[6]}$liveActivityTestMarker';
  }
  return fields.join('|');
}

Duration _notNegative(Duration duration) =>
    duration.isNegative ? Duration.zero : duration;
