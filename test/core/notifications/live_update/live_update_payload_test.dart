/// The `lu` push field → [LiveUpdatePush] contract (notify-server-go
/// `docs/LIVE_ACTIVITY_PAYLOAD.md` §2 and §5).
///
/// The shared vectors check every field of every vector
/// (`live_update_vectors_test.dart`); this pins the general rules around
/// them — the prefix carries a unix-seconds `ts`, an empty field is null, an
/// unknown version is not shown, a longer string is read and a shorter one
/// padded, and nothing unreadable throws.
library;

import 'package:dpip/core/notifications/live_update/live_update_payload.dart';
import 'package:flutter_test/flutter_test.dart';

/// The §5 example: TREM's 15 fields, closing with 序號 and 同時數.
const _trem =
    't|1795918651|u|1795932182|1|2|9|1795918651|23.95|121.71|花蓮縣近海|5.6|20|3|5|2|3|1|1';

/// CWA's 12 fields, closing with 序號 and 同時數.
const _cwa =
    'c|1150000124|u|1795888115|1|2|1|1795888105|23.95|121.71|花蓮縣近海|6.6|10|5|1|1';

void main() {
  test('reads every TREM field', () {
    final push = LiveUpdatePush.parse(_trem)!;
    final report = push.report;

    expect(push.source, LiveUpdateSource.trem);
    expect(push.eventId, '1795918651');
    expect(push.action, LiveUpdateAction.update);
    expect(push.ts, 1795932182);
    expect(report.serial, 2);
    expect(report.flags, 9);
    expect(report.isAlert, isTrue);
    expect(report.hasNsspe, isTrue);
    expect(report.isFinal, isFalse);
    expect(report.isCancelled, isFalse);
    expect(
      report.originTime,
      DateTime.fromMillisecondsSinceEpoch(1795918651000, isUtc: true),
    );
    expect(report.latitude, 23.95);
    expect(report.longitude, 121.71);
    expect(report.epicenter, '花蓮縣近海');
    expect(report.magnitude, 5.6);
    expect(report.depthKm, 20);
    expect(report.rk, 3);
    expect(report.maxEstimate, 5);
    expect(report.firstAlertSerial, 2);
    expect(report.localNsspe, 3);
  });

  test('reads every CWA field, and none of the TREM-only ones', () {
    final push = LiveUpdatePush.parse(_cwa)!;
    final report = push.report;

    expect(push.source, LiveUpdateSource.cwa);
    expect(push.ts, 1795888115);
    expect(report.maxEstimate, 5);
    expect(report.isAlert, isTrue);
    expect(report.rk, isNull);
    expect(report.firstAlertSerial, isNull);
    expect(report.localNsspe, 0);
  });

  group('序號 and 同時數', () {
    test('TREM fields 14 and 15, CWA fields 11 and 12', () {
      expect(LiveUpdatePush.parse(_trem)!.report.sequence, 1);
      expect(LiveUpdatePush.parse(_trem)!.report.concurrent, 1);
      expect(LiveUpdatePush.parse(_cwa)!.report.sequence, 1);
      expect(LiveUpdatePush.parse(_cwa)!.report.concurrent, 1);

      final trem = LiveUpdatePush.parse(
        _trem.replaceFirst(RegExp(r'\|1\|1$'), '|2|2'),
      )!.report;
      expect((trem.sequence, trem.concurrent), (2, 2));
      final cwa = LiveUpdatePush.parse(
        _cwa.replaceFirst(RegExp(r'\|1\|1$'), '|1|2'),
      )!.report;
      expect((cwa.sequence, cwa.concurrent), (1, 2));
      // CWA's maximum estimate is still field 10, not shifted by them.
      expect(cwa.maxEstimate, 5);
    });

    test('absent, empty or not a count from 1 reads as null', () {
      for (final tail in ['', '|', '|0|0', '|x|-1', '|1.5|2.0']) {
        final lu = _trem.replaceFirst(RegExp(r'\|1\|1$'), tail);
        final report = LiveUpdatePush.parse(lu)!.report;
        expect(report.sequence, isNull, reason: lu);
        expect(report.concurrent, isNull, reason: lu);
      }
    });
  });

  test('reads the lu key of a data map, and nothing else', () {
    expect(LiveUpdatePush.fromData({'lu': _trem})?.report.serial, 2);
    expect(LiveUpdatePush.fromData({'title': '地震速報', 'body': '花蓮'}), isNull);
    expect(LiveUpdatePush.fromData({'liveUpdate': _trem}), isNull);
  });

  test('the end action is read', () {
    expect(
      LiveUpdatePush.parse('t|1|e|1795888115|1|2|4|1795888105|||||||||0')
          ?.action,
      LiveUpdateAction.end,
    );
  });

  group('empty fields', () {
    test('are null, and an empty intensity is not 0', () {
      final report = LiveUpdatePush.parse(
        't|1|u|1795888115|1|1|0|1795888105|23.95|121.71|花蓮縣近海|4.6|10|1|||0',
      )!.report;
      expect(report.maxEstimate, isNull);
      expect(report.firstAlertSerial, isNull);

      final zero = LiveUpdatePush.parse(
        't|1|u|1795888115|1|2|0|1795888105|24.50|121.90|宜蘭縣外海|4.0|30|3|0||0',
      )!.report;
      expect(zero.maxEstimate, 0);
    });

    test('a cancel reads with no epicentre at all', () {
      final report = LiveUpdatePush.parse(
        't|1|e|1795888115|1|2|4|1795888105|||||||||0',
      )!.report;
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

  group('ts', () {
    test('a missing or unreadable ts is not shown', () {
      for (final ts in ['', 'x', '1795932182.5', '-1795932182', '0x6b0a1e16']) {
        expect(
          LiveUpdatePush.parse(_trem.replaceFirst('|1795932182|', '|$ts|')),
          isNull,
          reason: ts,
        );
      }
    });

    test('the format before ts is not read', () {
      // Its fourth field was the version: 1 is no unix time.
      expect(
        LiveUpdatePush.parse(
          't|1150000123|u|1|3|9|1795888105|22.78|121.38|臺東縣近海|6.2|20|4|5|2|5',
        ),
        isNull,
      );
      expect(
        LiveUpdatePush.parse(_trem.replaceFirst('|1795932182|', '|')),
        isNull,
      );
    });

    test('the smallest ts read is the first ten-digit unix time', () {
      String at(int ts) => _trem.replaceFirst('|1795932182|', '|$ts|');
      expect(LiveUpdatePush.parse(at(LiveUpdatePush.minTs))?.ts, 1000000000);
      expect(LiveUpdatePush.parse(at(LiveUpdatePush.minTs - 1)), isNull);
    });
  });

  group('versions and lengths', () {
    test('an unknown version is not shown', () {
      expect(
        LiveUpdatePush.parse(
          _trem.replaceFirst('|1795932182|1|', '|1795932182|2|'),
        ),
        isNull,
      );
      expect(
        LiveUpdatePush.parse(
          _trem.replaceFirst('|1795932182|1|', '|1795932182||'),
        ),
        isNull,
      );
    });

    test('fields past the ones this version reads are ignored', () {
      final report = LiveUpdatePush.parse('$_trem|7|extra')!.report;
      expect(report.localNsspe, 3);
      expect(report.concurrent, 1);
    });

    test('fields a shorter string leaves out read as empty', () {
      final report = LiveUpdatePush.parse(
        't|1|u|1795888115|1|3|0|1795888105|23.95|121.71|花蓮縣近海|5.8|20|4',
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
        'x|1|u|1795888115|1|3|0|1795888105',
        't||u|1795888115|1|3|0|1795888105',
        't|1|x|1795888115|1|3|0|1795888105',
      ]) {
        expect(LiveUpdatePush.parse(lu), isNull, reason: lu);
      }
    });

    test('a report without serial, flags or origin', () {
      for (final lu in [
        't|1|u|1795888115|1||0|1795888105',
        't|1|u|1795888115|1|3||1795888105',
        't|1|u|1795888115|1|3|0|',
        't|1|u|1795888115|1|three|0|1795888105',
      ]) {
        expect(LiveUpdatePush.parse(lu), isNull, reason: lu);
      }
    });

    test('a value off its scale reads as absent, the rest is kept', () {
      final report = LiveUpdatePush.parse(
        't|1|u|1795888115|1|3|0|1795888105|x|121.71|花蓮縣近海|5.8|20|9|10||-1',
      )!.report;
      expect(report.latitude, isNull);
      expect(report.longitude, 121.71);
      expect(report.rk, isNull);
      expect(report.maxEstimate, isNull);
      expect(report.localNsspe, 0);
    });
  });

  test('encoding gives back the fields it read', () {
    for (final lu in [
      _trem,
      _cwa,
      't|1795918651|u|1795932182|1|2|9|1795918651|23.95|121.71|花蓮縣近海|5.6|20|3|5|2|3',
      'c|1150000124|u|1795888115|1|2|1|1795888105|23.95|121.71|花蓮縣近海|6.6|10|5',
      't|1150000123|e|1795888115|1|2|4|1795888105|||||||||0',
      't|1150000123|u|1795888115|1|1|8|1795888105|23.99|121.60|花蓮縣|1.0|10|2|3||3',
      't|1150000123|u|1795888115|1|2|0|1795888105|24.50|121.90|宜蘭縣外海|4.0|30|3|0||0',
    ]) {
      expect(LiveUpdatePush.parse(lu)!.encode(), lu);
    }
  });
}
