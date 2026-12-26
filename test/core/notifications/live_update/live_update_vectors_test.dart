/// This app against the shared vectors in
/// `test/fixtures/live_activity/payload_vectors.json` — the file the notify
/// server and the iOS widget test against too.
///
/// Each vector's `lu` must parse to its `parsed` fields, and draw its
/// `expected` display. The app's own estimate at the location is taken from
/// the file here (`appEstimateLevel`, `arrival`), so this checks the parsing
/// and the rules alone; that the estimate itself gives those numbers is
/// `test/features/earthquake/domain/live_update/live_update_local_test.dart`.
library;

import 'package:dpip/core/notifications/live_update/live_update_card.dart';
import 'package:dpip/core/notifications/live_update/live_update_payload.dart';
import 'package:dpip/core/notifications/live_update/live_update_presentation.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'payload_vectors.dart';

final _file = payloadVectorsFile;
final _vectors = payloadVectors;
final _zh = lookupAppLocalizations(const Locale('zh', 'TW'));

String _hex(int argb) =>
    '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

void main() {
  test('the file is the format this test reads', () {
    expect(_file['format'], 'dpip-live-activity-payload-vectors');
    expect(_file['formatVersion'], 1);
    expect(_vectors, isNotEmpty);
  });

  for (final vector in _vectors) {
    final name = vector['name'] as String;
    final parsed = vector['parsed'] as Map<String, dynamic>;
    final expected = vector['expected'] as Map<String, dynamic>;

    group(name, () {
      late LiveUpdatePush push;
      setUp(() => push = LiveUpdatePush.parse(vector['lu'] as String)!);

      test('the lu prefix', () {
        final prefix = vector['luPrefix'] as Map<String, dynamic>;
        expect(push.source.code, prefix['source']);
        expect(push.source.name, vector['provider']);
        expect(push.eventId, prefix['eventId']);
        expect(push.action.code, prefix['action']);
        expect(push.ts, prefix['ts']);
        expect(push.report.encode(push.source), vector['d']);
      });

      test('parses to its fields', () {
        final report = push.report;
        final actual = {
          'version': LiveUpdateReport.version,
          'serial': report.serial,
          'flags': report.flags,
          'originTime': report.originTime.millisecondsSinceEpoch ~/ 1000,
          'lat': report.latitude,
          'lng': report.longitude,
          'epicenter': report.epicenter,
          'magnitude': report.magnitude,
          'depth': report.depthKm,
          'maxEstimate': report.maxEstimate,
          if (push.source == LiveUpdateSource.trem) ...{
            'rk': report.rk,
            'firstAlertSerial': report.firstAlertSerial,
            'localNsspe': report.localNsspe,
          },
          'sequence': report.sequence,
          'concurrent': report.concurrent,
          'alert': report.isAlert,
          'final': report.isFinal,
          'cancel': report.isCancelled,
          'hasNsspe': report.hasNsspe,
        };
        expect(actual, parsed);
      });

      test('draws its expected display', () {
        final level = expected['appEstimateLevel'] as int?;
        final arrival = expected['arrival'];
        final local = level == null
            ? null
            : (
                level: level,
                arrival: DateTime.fromMillisecondsSinceEpoch(
                  arrival! as int,
                  isUtc: true,
                ),
              );
        final p = presentLiveUpdate(
          push,
          _zh,
          now: push.report.originTime,
          local: local,
        );
        final f = p.fields;

        expect(f.kind, expected['kind']);
        expect(f.concurrency, expected['concurrency']);
        expect(_hex(f.kindColor), expected['kindColor']);
        expect(f.report, expected['report']);
        expect(f.source, expected['source']);
        expect(f.precision, expected['precision']);
        expect(f.epicenter, expected['epicenter']);
        expect(f.magnitude, expected['magnitude']);
        expect(f.depth, expected['depth']);
        expect(f.maxEstimate, expected['maxEstimate']);
        expect(f.localIntensity, expected['localIntensity']);
        expect(f.localLabel, expected['localLabel']);
        expect(f.ring, expected['ring']);
        expect(p.tile.ringed, expected['ring']);
        expect(f.note, expected['note']);
        expect(f.disclaimer, expected['disclaimer']);
        switch (p.chip) {
          case LiveUpdateCountdown(arrival: final at):
            expect(at.millisecondsSinceEpoch, arrival);
          case LiveUpdateChipText(:final text):
            expect(text, arrival);
        }
      });
    });
  }
}
