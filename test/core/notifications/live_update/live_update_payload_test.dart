/// The `lu` push field → [LiveUpdatePush] contract (notify-server-go
/// `docs/LIVE_ACTIVITY_PAYLOAD.md` §2 and §5).
///
/// The shared vectors check every field of every vector
/// (`live_update_vectors_test.dart`); this pins the general rules around
/// them — an empty field is null, an unknown version is not shown, a longer
/// string is read and a shorter one padded, and nothing unreadable throws.
library;

import 'package:dpip/core/notifications/live_update/live_update_payload.dart';
import 'package:flutter_test/flutter_test.dart';

const _trem =
    't|1150000123|u|1|3|9|1795888105|22.78|121.38|臺東縣近海|6.2|20|4|5|2|5';
const _cwa = 'c|1150000124|u|1|2|1|1795888105|23.95|121.71|花蓮縣近海|6.6|10|5';

void main() {
  test('reads every TREM field', () {
    final push = LiveUpdatePush.parse(_trem)!;
    final report = push.report;

    expect(push.source, LiveUpdateSource.trem);
    expect(push.eventId, '1150000123');
    expect(push.action, LiveUpdateAction.update);
    expect(report.serial, 3);
    expect(report.flags, 9);
    expect(report.isAlert, isTrue);
    expect(report.hasNsspe, isTrue);
    expect(report.isFinal, isFalse);
    expect(report.isCancelled, isFalse);
    expect(report.originTime, DateTime.utc(2026, 11, 28, 17, 48, 25));
    expect(report.latitude, 22.78);
    expect(report.longitude, 121.38);
    expect(report.epicenter, '臺東縣近海');
    expect(report.magnitude, 6.2);
    expect(report.depthKm, 20);
    expect(report.rk, 4);
    expect(report.maxEstimate, 5);
    expect(report.firstAlertSerial, 2);
    expect(report.localNsspe, 5);
  });

  test('reads every CWA field, and none of the TREM-only ones', () {
    final push = LiveUpdatePush.parse(_cwa)!;
    final report = push.report;

    expect(push.source, LiveUpdateSource.cwa);
    expect(report.maxEstimate, 5);
    expect(report.isAlert, isTrue);
    expect(report.rk, isNull);
    expect(report.firstAlertSerial, isNull);
    expect(report.localNsspe, 0);
  });

  test('reads the lu key of a data map, and nothing else', () {
    expect(LiveUpdatePush.fromData({'lu': _trem})?.report.serial, 3);
    expect(LiveUpdatePush.fromData({'title': '地震速報', 'body': '花蓮'}), isNull);
    expect(LiveUpdatePush.fromData({'liveUpdate': _trem}), isNull);
  });

  test('the end action is read', () {
    expect(
      LiveUpdatePush.parse('t|1|e|1|2|4|1795888105|||||||||0')?.action,
      LiveUpdateAction.end,
    );
  });

  group('empty fields', () {
    test('are null, and an empty intensity is not 0', () {
      final report = LiveUpdatePush.parse(
        't|1|u|1|1|0|1795888105|23.95|121.71|花蓮縣近海|4.6|10|1|||0',
      )!.report;
      expect(report.maxEstimate, isNull);
      expect(report.firstAlertSerial, isNull);

      final zero = LiveUpdatePush.parse(
        't|1|u|1|2|0|1795888105|24.50|121.90|宜蘭縣外海|4.0|30|3|0||0',
      )!.report;
      expect(zero.maxEstimate, 0);
    });

    test('a cancel reads with no epicentre at all', () {
      final report = LiveUpdatePush.parse('t|1|e|1|2|4|1795888105|||||||||0')!
          .report;
      expect(report.isCancelled, isTrue);
      expect(report.latitude, isNull);
      expect(report.longitude, isNull);
      expect(report.epicenter, isNull);
      expect(report.magnitude, isNull);
      expect(report.depthKm, isNull);
      expect(report.rk, isNull);
      expect(report.maxEstimate, isNull);
    });
  });

  group('versions and lengths', () {
    test('an unknown version is not shown', () {
      expect(
        LiveUpdatePush.parse(_trem.replaceFirst('|u|1|', '|u|2|')),
        isNull,
      );
      expect(LiveUpdatePush.parse(_trem.replaceFirst('|u|1|', '|u||')), isNull);
    });

    test('fields past the ones this version reads are ignored', () {
      final report = LiveUpdatePush.parse('$_trem|7|extra')!.report;
      expect(report.localNsspe, 5);
    });

    test('fields a shorter string leaves out read as empty', () {
      final report = LiveUpdatePush.parse(
        't|1|u|1|3|0|1795888105|23.95|121.71|花蓮縣近海|5.8|20|4',
      )!.report;
      expect(report.rk, 4);
      expect(report.maxEstimate, isNull);
      expect(report.firstAlertSerial, isNull);
      expect(report.localNsspe, 0);
    });
  });

  group('unusable', () {
    test('a prefix it cannot read', () {
      for (final lu in [
        '',
        't|1|u',
        'x|1|u|1|3|0|1795888105',
        't||u|1|3|0|1795888105',
        't|1|x|1|3|0|1795888105',
      ]) {
        expect(LiveUpdatePush.parse(lu), isNull, reason: lu);
      }
    });

    test('a report without serial, flags or origin', () {
      for (final lu in [
        't|1|u|1||0|1795888105',
        't|1|u|1|3||1795888105',
        't|1|u|1|3|0|',
        't|1|u|1|three|0|1795888105',
      ]) {
        expect(LiveUpdatePush.parse(lu), isNull, reason: lu);
      }
    });

    test('a value off its scale reads as absent, the rest is kept', () {
      final report = LiveUpdatePush.parse(
        't|1|u|1|3|0|1795888105|x|121.71|花蓮縣近海|5.8|20|9|10||-1',
      )!.report;
      expect(report.latitude, isNull);
      expect(report.longitude, 121.71);
      expect(report.rk, isNull);
      expect(report.maxEstimate, isNull);
      expect(report.localNsspe, 0);
    });
  });

  test('encoding gives back the string it was read from', () {
    for (final lu in [
      _trem,
      _cwa,
      't|1150000123|e|1|2|4|1795888105|||||||||0',
      't|1150000123|u|1|1|8|1795888105|23.99|121.60|花蓮縣|1.0|10|2|3||3',
      't|1150000123|u|1|2|0|1795888105|24.50|121.90|宜蘭縣外海|4.0|30|3|0||0',
    ]) {
      expect(LiveUpdatePush.parse(lu)!.encode(), lu);
    }
  });
}
