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
import 'package:dpip/features/earthquake/domain/eew.dart';
import 'package:dpip/features/earthquake/domain/eew_local_estimate.dart';
import 'package:dpip/features/earthquake/domain/seismic_travel_time.dart';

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
}

/// How a scenario finishes.
enum LiveActivityEnding {
  /// The reports, then the S wave arrives, then the activity ends.
  arrival,

  /// The last report (the final one) comes after the S wave has arrived.
  finalAfterArrival,

  /// The last report is the cancellation; no arrival.
  cancel,
}

/// One scripted earthquake. [reports] are §2 strings with `{origin}` in the
/// origin field; the plan fills in the time and marks the epicentre as a test.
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

/// The seven scenarios. Every one of the nine shared vectors appears in one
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

  /// How long the activity stays after its end action.
  static const dismissAfter = Duration(seconds: 4);

  /// From the start to the activity's removal.
  Duration get duration => actions.last.at + dismissAfter;
}

/// Time between two reports of a scenario.
const _reportGap = Duration(seconds: 6);

/// How long the countdown runs, from the report the arrival is computed for.
const _countdown = Duration(seconds: 15);

/// How far back the origin is when there is no arrival to fit.
const _lead = Duration(seconds: 3);

/// How long the activity stays up after the arrival, or after a final report
/// or cancellation, before it ends.
const _settle = Duration(seconds: 5);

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
  final reports = scenario.reports;
  final arrivalReport = reports.indexWhere(_hasSource);
  final travel = arrivalReport < 0 || observer == null
      ? null
      : _travelTime(reports[arrivalReport], observer, table);
  final countdownEnds =
      _reportGap * (arrivalReport < 0 ? 0 : arrivalReport) + _countdown;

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
  // When the S wave arrives, after the scenario starts (never before it).
  final arrivalAt = arrival == null
      ? null
      : _notNegative(arrival.difference(now));

  String fill(String template) =>
      _mark(template.replaceFirst(liveActivityOriginField, '$originSeconds'));

  final eventId = _eventId(scenario, now);
  final actions = <LiveActivityAction>[];
  void report(Duration at, String template, {required bool first}) {
    actions.add(
      LiveActivityAction(
        at: at,
        kind: first
            ? LiveActivityActionKind.start
            : LiveActivityActionKind.update,
        eventId: eventId,
        d: fill(template),
        staleAt: arrival,
      ),
    );
  }

  final last = reports.length - 1;
  for (var i = 0; i < reports.length; i++) {
    var at = _reportGap * i;
    if (i == last &&
        i > 0 &&
        scenario.ending == LiveActivityEnding.finalAfterArrival) {
      final afterArrival =
          (arrivalAt ?? _countdown) + const Duration(seconds: 2);
      if (afterArrival > at) at = afterArrival;
    }
    report(at, reports[i], first: i == 0);
  }

  var endAt = actions.last.at + _settle;
  if (scenario.ending == LiveActivityEnding.arrival) {
    // The arrival: on time when it can be computed, otherwise once the last
    // report has been read; stale from then on, so 抵達 shows either way.
    final fallback = actions.last.at + _settle;
    var at = arrivalAt ?? fallback;
    final earliest = actions.last.at + const Duration(seconds: 2);
    if (at < earliest) at = earliest;
    actions.add(
      LiveActivityAction(
        at: at,
        kind: LiveActivityActionKind.update,
        eventId: eventId,
        d: actions.last.d,
        staleAt: now.add(at),
      ),
    );
    endAt = at + _settle;
  }
  actions.add(
    LiveActivityAction(
      at: endAt,
      kind: LiveActivityActionKind.end,
      eventId: eventId,
      d: actions.last.d,
      staleAt: actions.last.staleAt,
    ),
  );

  return LiveActivityPlan(
    id: scenario.id,
    source: scenario.source,
    actions: actions,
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
