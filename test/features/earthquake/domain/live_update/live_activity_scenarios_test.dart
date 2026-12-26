/// The notification test page's scripted earthquakes. They must speak the
/// real push format (the Swift parser reads the fixture this writes), cover
/// every shared vector, mark every epicentre as a test, and finish in about
/// half a minute with a visible countdown.
library;

import 'dart:convert';
import 'dart:io';

import 'package:dpip/core/models/lat_lng.dart';
import 'package:dpip/features/earthquake/domain/eew/eew.dart';
import 'package:dpip/features/earthquake/domain/eew/eew_local_estimate.dart';
import 'package:dpip/features/earthquake/domain/eew/seismic_travel_time.dart';
import 'package:dpip/features/earthquake/domain/live_update/live_activity_scenarios.dart';
import 'package:flutter_test/flutter_test.dart';

/// Three seconds after the shared vectors' origin, so a scenario planned with
/// no observer carries the vectors' own origin.
final _now = DateTime.fromMillisecondsSinceEpoch(1795888108000, isUtc: true);

/// 花蓮縣花蓮市's centroid, the vectors' location.
const _hualien = LatLng(23.9820651, 121.6067705);

const _fixture = 'test/fixtures/live_activity/scenario_strings.json';

void main() {
  late SeismicTravelTimeTable table;

  setUpAll(() {
    final file = [
      'assets/travel_time.json.Z',
      'assets/travel_time.json.gz',
    ].map(File.new).firstWhere((file) => file.existsSync());
    final json = jsonDecode(
      utf8.decode(gzip.decode(file.readAsBytesSync())),
    ) as Map<String, dynamic>;
    table = SeismicTravelTimeTable({
      for (final entry in json.entries)
        int.parse(entry.key): [
          for (final row in entry.value as List)
            (
              p: ((row as Map)['P'] as num).toDouble(),
              r: (row['R'] as num).toDouble(),
              s: (row['S'] as num).toDouble(),
            ),
        ],
    });
  });

  List<LiveActivityPlan> plans({LatLng? observer, bool withTable = true}) => [
    for (final scenario in liveActivityScenarios)
      planLiveActivityScenario(
        scenario,
        now: _now,
        observer: observer,
        table: withTable ? table : null,
      ),
  ];

  test('one scenario per id, in the page order', () {
    expect(
      liveActivityScenarios.map((s) => s.id),
      LiveActivityScenarioId.values,
    );
  });

  test('every string is the push format, with a marked epicentre', () {
    for (final plan in [...plans(), ...plans(observer: _hualien)]) {
      for (final action in plan.actions) {
        final fields = action.d.split('|');
        expect(fields.first, '1', reason: action.d);
        expect(
          fields,
          // 序號|同時數 (§9.5) only where a scenario has two quakes.
          anyOf(
            hasLength(plan.source == LiveActivitySource.trem ? 13 : 10),
            hasLength(plan.source == LiveActivitySource.trem ? 15 : 12),
          ),
          reason: action.d,
        );
        expect(int.tryParse(fields[3]), isNotNull, reason: action.d);
        expect(action.d, isNot(contains(liveActivityOriginField)));
        if (fields[6].isNotEmpty) {
          expect(fields[6], endsWith(liveActivityTestMarker));
          expect(
            fields[6].indexOf(liveActivityTestMarker),
            fields[6].length - liveActivityTestMarker.length,
            reason: 'marked once',
          );
        }
      }
      expect(plan.eventIds, isNotEmpty);
      for (final eventId in plan.eventIds) {
        expect(eventId, startsWith('test-'));
      }
      for (final action in plan.actions) {
        expect(plan.eventIds, contains(action.eventId));
      }
    }
  });

  test('every shared vector appears in a scenario', () {
    final vectors =
        jsonDecode(
              File('test/fixtures/live_activity/payload_vectors.json')
                  .readAsStringSync(),
            )['vectors']
            as List;
    final played = {
      for (final plan in plans())
        for (final action in plan.actions)
          action.d.replaceAll(liveActivityTestMarker, ''),
    };
    for (final vector in vectors.cast<Map<String, dynamic>>()) {
      expect(played, contains(vector['d']), reason: '${vector['name']}');
    }
    expect(vectors, hasLength(10));
  });

  /// iOS starts a Live Activity only while the app is in front, and the user
  /// leaves for the Lock Screen soon after the tap: every start comes inside
  /// the first moments; after that only updates and ends, which work from
  /// the background.
  test('every activity starts while the app is still in front', () {
    for (final plan in [
      ...plans(),
      ...plans(observer: _hualien),
      ...plans(observer: _hualien, withTable: false),
    ]) {
      for (final action in plan.actions) {
        if (action.kind != LiveActivityActionKind.start) continue;
        expect(
          action.at,
          lessThanOrEqualTo(liveActivityForegroundWindow),
          reason: '${plan.id.name} ${action.eventId}',
        );
      }
    }
  });

  test('a scenario starts, ends, and runs about half a minute', () {
    for (final plan in [
      ...plans(),
      ...plans(observer: _hualien),
      ...plans(observer: _hualien, withTable: false),
    ]) {
      final actions = plan.actions;
      expect(actions.first.kind, LiveActivityActionKind.start);
      expect(actions.first.at, Duration.zero);
      expect(actions.last.kind, LiveActivityActionKind.end);
      // Each quake's activity starts once, first, and ends once, last.
      for (final eventId in plan.eventIds) {
        final own = [
          for (final a in actions)
            if (a.eventId == eventId) a.kind,
        ];
        expect(own.first, LiveActivityActionKind.start, reason: eventId);
        expect(own.last, LiveActivityActionKind.end, reason: eventId);
        expect(own.where((k) => k != LiveActivityActionKind.update), [
          LiveActivityActionKind.start,
          LiveActivityActionKind.end,
        ], reason: eventId);
      }
      for (var i = 1; i < actions.length; i++) {
        expect(actions[i].at >= actions[i - 1].at, isTrue);
      }
      expect(plan.duration, lessThanOrEqualTo(const Duration(seconds: 34)));
      // A cancellation is its own end, at once; everything else runs past
      // its arrival redraw.
      expect(
        plan.duration,
        greaterThanOrEqualTo(
          plan.id == LiveActivityScenarioId.tremCancel
              ? const Duration(seconds: 6)
              : const Duration(seconds: 10),
        ),
      );
    }
  });

  /// The S wave from 臺東縣近海 takes 37.7 s to reach 花蓮市: the origin
  /// moves back so the countdown ends 15 s after the report appears.
  test('a far arrival moves the origin back into a short countdown', () {
    final scenario = liveActivityScenarios.firstWhere(
      (s) => s.id == LiveActivityScenarioId.tremLocalOverride,
    );
    final plan = planLiveActivityScenario(
      scenario,
      now: _now,
      observer: _hualien,
      table: table,
    );
    final origin = int.parse(plan.actions.first.d.split('|')[3]);
    final arrival = DateTime.fromMillisecondsSinceEpoch(
      origin * 1000 + 37716,
      isUtc: true,
    );
    final countdown = arrival.difference(_now);
    expect(countdown.inMilliseconds, inInclusiveRange(10000, 20000));
    // Every step carries the server's stale-date, 2 s after the S wave, and
    // its arrival redraw comes then.
    expect(plan.actions.first.staleAt, arrival.add(const Duration(seconds: 2)));
    final arriving = plan.actions[plan.actions.length - 2];
    expect(arriving.at, countdown + const Duration(seconds: 2));
    expect(arriving.staleAt, _now.add(arriving.at));
    expect(arriving.d, plan.actions[plan.actions.length - 3].d);
  });

  /// The bug this guards: the widget counted 1:23 down for 臺東縣近海
  /// because the plan had assumed no observer. Wherever the stored position
  /// is — on the epicentre, across the island, on an outlying island — the
  /// widget's own estimate for it reaches zero 10–20 s after the countdown
  /// first shows.
  test('every countdown starts at 10–20 s wherever the observer is', () {
    const observers = <String, LatLng>{
      '花蓮市': _hualien,
      '臺北市': LatLng(25.0329694, 121.5654177),
      '臺東市': LatLng(22.7583, 121.1444),
      '高雄市': LatLng(22.6273, 120.3014),
      '恆春鎮': LatLng(22.0039, 120.7437),
      '蘭嶼鄉': LatLng(22.0447, 121.5486),
      '金門縣': LatLng(24.4329, 118.3171),
      '連江縣': LatLng(26.1597, 119.9517),
    };
    for (final scenario in liveActivityScenarios) {
      final epicentres = {
        for (final report in scenario.reports)
          if (report.split('|')[4].isNotEmpty)
            report.split('|')[6]: LatLng(
              double.parse(report.split('|')[4]),
              double.parse(report.split('|')[5]),
            ),
      };
      for (final MapEntry(key: place, value: observer) in {
        ...observers,
        ...epicentres,
      }.entries) {
        final plan = planLiveActivityScenario(
          scenario,
          now: _now,
          observer: observer,
          table: table,
        );
        // Each quake's own first countdown.
        for (final eventId in plan.eventIds) {
          final first = plan.actions.firstWhere(
            (action) =>
                action.eventId == eventId &&
                _widgetArrival(action.d, observer, table) != null,
          );
          final arrival = _widgetArrival(first.d, observer, table)!;
          final countdown = arrival.difference(_now.add(first.at));
          expect(
            countdown.inMilliseconds,
            inInclusiveRange(10000, 20000),
            reason: '${scenario.id.name} $eventId at $place: $countdown',
          );
        }
      }
    }
  });

  /// §9.5 on the test page: the first quake alone; the second as 2/2 and the
  /// first as 1/2; the first ends and the second is alone again (1/1). Each
  /// is its own activity, and both are up between the second's start and
  /// the first's end.
  test('two quakes at once number themselves, then the survivor is alone', () {
    final scenario = liveActivityScenarios.firstWhere(
      (s) => s.id == LiveActivityScenarioId.tremTwoQuakes,
    );
    for (final plan in [
      planLiveActivityScenario(scenario, now: _now),
      planLiveActivityScenario(
        scenario,
        now: _now,
        observer: _hualien,
        table: table,
      ),
    ]) {
      final [first, second] = plan.eventIds;
      expect(first, endsWith('-a'));
      expect(second, endsWith('-b'));
      String position(String d) => d.split('|').skip(13).join('|');
      expect(
        [
          for (final a in plan.actions)
            '${a.kind.name} ${a.eventId == first ? 'first' : 'second'} '
                '${position(a.d)}',
        ],
        [
          'start first 1|1',
          'start second 2|2',
          'update first 1|2',
          'update first 1|2',
          'end first 1|2',
          'update second 1|1',
          'update second 1|1',
          'end second 1|1',
        ],
      );
      final secondStart = plan.actions[1].at;
      final firstEnd = plan.actions[4].at;
      expect(secondStart, const Duration(milliseconds: 1500));
      expect(firstEnd, greaterThan(secondStart));
      // The first is gone before the second's arrival: 1/1 comes first.
      expect(plan.actions[6].at, greaterThan(firstEnd));
      expect(plan.actions[3].staleAt, _now.add(plan.actions[3].at));
      expect(plan.actions[6].staleAt, _now.add(plan.actions[6].at));
    }
  });

  test('a near arrival moves the origin after now to keep the countdown', () {
    final scenario = liveActivityScenarios.firstWhere(
      (s) => s.id == LiveActivityScenarioId.cwaReports,
    );
    final plan = planLiveActivityScenario(
      scenario,
      now: _now,
      observer: const LatLng(23.95, 121.71),
      table: table,
    );
    final origin = int.parse(plan.actions.first.d.split('|')[3]);
    expect(origin * 1000, greaterThan(_now.millisecondsSinceEpoch));
    // The stale-date is the arrival redraw's instant, 2 s after the S wave.
    final countdown = plan.actions.first.staleAt!.difference(_now);
    expect(countdown.inMilliseconds, inInclusiveRange(16000, 17000));
  });

  test('without an observer, the arrival is the stale-date', () {
    for (final plan in plans()) {
      expect(plan.actions.first.d.split('|')[3], '1795888105');
      // No arrival to compute: the reports carry no stale-date, and the
      // arrival redraw marks the content stale from its own instant; a step
      // after it (a final report, the end) carries that same instant.
      for (final action in plan.actions) {
        final stale = action.staleAt;
        if (stale == null) continue;
        expect(stale.isAfter(_now.add(action.at)), isFalse);
      }
      final redraws = [
        for (final a in plan.actions)
          if (a.staleAt != null && a.staleAt == _now.add(a.at)) a,
      ];
      // A cancellation has no arrival, and no redraw for one.
      if (plan.id != LiveActivityScenarioId.tremCancel) {
        expect(redraws, isNotEmpty, reason: plan.id.name);
      }
    }
  });

  test('as the server sends it: a redraw, a final update, then the end', () {
    final final_ = planLiveActivityScenario(
      liveActivityScenarios.firstWhere(
        (s) => s.id == LiveActivityScenarioId.tremFinal,
      ),
      now: _now,
      observer: _hualien,
      table: table,
    );
    final redrawAt = final_.actions.first.staleAt!;
    expect(final_.actions.map((a) => a.kind), [
      LiveActivityActionKind.start,
      LiveActivityActionKind.update,
      LiveActivityActionKind.update,
      LiveActivityActionKind.end,
    ]);
    // The arrival redraw, 2 s after the S wave, showing what was there.
    expect(_now.add(final_.actions[1].at), redrawAt);
    expect(final_.actions[1].d, final_.actions[0].d);
    // The final report is an update, after the arrival — not the end.
    final finalReport = final_.actions[2];
    expect(finalReport.d.split('|')[2], '3');
    expect(_now.add(finalReport.at).isAfter(redrawAt), isTrue);
    // The end after the last push, with its content.
    expect(final_.actions.last.d, finalReport.d);
    expect(final_.actions.last.at, greaterThan(finalReport.at));

    // A cancellation is the end itself, at once, as the server sends it.
    final cancel = planLiveActivityScenario(
      liveActivityScenarios.firstWhere(
        (s) => s.id == LiveActivityScenarioId.tremCancel,
      ),
      now: _now,
    );
    expect(cancel.actions.map((a) => a.kind), [
      LiveActivityActionKind.start,
      LiveActivityActionKind.end,
    ]);
    expect(cancel.actions.last.d.split('|')[2], '4');
  });

  /// The strings the Swift test parses with the production parser
  /// (`EEWScenarioStringsTests`). Regenerate with
  /// `tool/dev/test.sh --update-goldens <this file>`.
  test('the Swift fixture is these scenarios', () {
    final expected =
        '${const JsonEncoder.withIndent('  ').convert({
          'about': 'Generated by test/features/earthquake/domain/live_update/live_activity_scenarios_test.dart from lib/features/earthquake/domain/live_update/live_activity_scenarios.dart (no observer, origin 1795888105). Do not edit by hand.',
          'scenarios': [
            for (final plan in plans()) {
                'id': plan.id.name,
                'provider': plan.source.provider,
                'eventIds': plan.eventIds,
                'd': [for (final action in plan.actions) action.d],
              },
          ],
        })}\n';
    final file = File(_fixture);
    if (autoUpdateGoldenFiles) file.writeAsStringSync(expected);
    expect(file.readAsStringSync(), expected);
  });
}

/// When the widget puts the S-wave arrival for [d] at [observer]: the origin
/// in [d] plus the app's own travel time; null with no source parameters.
DateTime? _widgetArrival(
  String d,
  LatLng observer,
  SeismicTravelTimeTable table,
) {
  final fields = d.split('|');
  final lat = double.tryParse(fields[4]);
  final lng = double.tryParse(fields[5]);
  final magnitude = double.tryParse(fields[7]);
  final depth = double.tryParse(fields[8]);
  if (lat == null ||
      lng == null ||
      magnitude == null ||
      magnitude == 1.0 ||
      depth == null) {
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
  return DateTime.fromMillisecondsSinceEpoch(
    int.parse(fields[3]) * 1000,
    isUtc: true,
  ).add(estimate.sArrival);
}
