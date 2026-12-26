/// The display rules of notify-server-go `docs/LIVE_ACTIVITY_PAYLOAD.md` §3
/// and §3.1, one group per rule, around the shared vectors
/// (`live_update_vectors_test.dart`): the edges a vector does not reach, the
/// layout, the colours, the other languages and the expiry.
library;

import 'package:dpip/core/notifications/live_update/live_update_card.dart';
import 'package:dpip/core/notifications/live_update/live_update_local_estimate.dart';
import 'package:dpip/core/notifications/live_update/live_update_payload.dart';
import 'package:dpip/core/notifications/live_update/live_update_presentation.dart';
import 'package:dpip/core/notifications/live_update/live_update_rules.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final _zh = lookupAppLocalizations(const Locale('zh', 'TW'));

/// 2026-11-29 01:48:25 Taipei.
const _origin = 1795888105;

/// Any push's `ts`: ordering is decided natively, not here.
const _ts = 1795888115;
final _originTime = DateTime.fromMillisecondsSinceEpoch(
  _origin * 1000,
  isUtc: true,
);
final _now = _originTime.add(const Duration(seconds: 2));

/// A TREM report from its fields after the version; the defaults are a plain
/// usable forecast. [concurrency] is the closing `序號|同時數`, left off when
/// null.
LiveUpdatePush _trem({
  int serial = 3,
  int flags = 0,
  String lat = '23.95',
  String lng = '121.71',
  String loc = '花蓮縣近海',
  String mag = '5.8',
  String depth = '20',
  String rk = '4',
  String max = '4',
  String firstAlert = '',
  String localNsspe = '0',
  String action = 'u',
  String? concurrency,
}) => LiveUpdatePush.parse(
  't|1|$action|$_ts|1|$serial|$flags|$_origin|$lat|$lng|$loc|$mag|$depth|$rk|$max|'
  '$firstAlert|$localNsspe${concurrency == null ? '' : '|$concurrency'}',
)!;

LiveUpdatePush _cwa({
  int flags = 0,
  String max = '5',
  String action = 'u',
  String? concurrency,
}) => LiveUpdatePush.parse(
  'c|2|$action|$_ts|1|2|$flags|$_origin|23.95|121.71|花蓮縣近海|6.6|10|$max'
  '${concurrency == null ? '' : '|$concurrency'}',
)!;

LiveUpdateLocalEstimate _local(int level, {int seconds = 20}) =>
    (level: level, arrival: _originTime.add(Duration(seconds: seconds)));

LiveUpdatePresentation _present(
  LiveUpdatePush push, {
  LiveUpdateLocalEstimate? local,
  AppLocalizations? l10n,
  DateTime? now,
}) => presentLiveUpdate(
  push,
  l10n ?? _zh,
  now: now ?? _now,
  local: local ?? _local(3),
);

void main() {
  group('layout', () {
    test('TREM has four lines; a missing note keeps its place as a dash', () {
      final p = _present(_trem());
      expect(p.lines, [
        '花蓮縣近海 · M5.8 · 20 km · 01:48:25',
        '所在地預估 3級 · ■ 最大預估 4級',
        '—',
        '最終結果應以氣象署發布之內容為準',
      ]);
    });

    test('CWA has no note and no disclaimer, so it is two lines', () {
      final p = _present(_cwa(flags: 1), local: _local(4));
      expect(p.lines, [
        '花蓮縣近海 · M6.6 · 10 km · 01:48:25',
        '所在地預估 4級 · ■ 最大預估 5弱',
      ]);
      expect(p.fields.note, isNull);
      expect(p.fields.disclaimer, isNull);
    });

    test('title and header', () {
      final p = _present(_trem(flags: 1));
      expect(p.title, '緊急地震速報 #3');
      expect(p.subText, 'TREM · 精度可用');
      expect(_present(_cwa()).subText, '氣象署');
      expect(_present(_trem(rk: '')).subText, 'TREM');
    });

    test('CWA and TREM never share a notification', () {
      expect(_present(_cwa()).key, 'cwa:2');
      expect(_present(_trem()).key, 'trem:1');
    });
  });

  group('several quakes at once (序號/同時數)', () {
    test('1/2 and 2/2 follow the kind, before the report number', () {
      final first = _present(_trem(flags: 1, concurrency: '1|2'));
      expect(first.fields.concurrency, '1/2');
      expect(first.title, '緊急地震速報 1/2 #3');

      final second = _present(_trem(serial: 5, concurrency: '2|2'));
      expect(second.fields.concurrency, '2/2');
      expect(second.title, '地震速報 2/2 #5');
    });

    test('nothing for 1/1, an absent pair or an empty one', () {
      for (final concurrency in ['1|1', null, '|', '1|', '|2', '3|2', '0|2']) {
        final p = _present(_trem(flags: 1, concurrency: concurrency));
        expect(p.fields.concurrency, isNull, reason: concurrency);
        expect(p.title, '緊急地震速報 #3', reason: concurrency);
      }
    });

    test('CWA, from its own two closing fields', () {
      final p = _present(_cwa(flags: 1, concurrency: '2|2'));
      expect(p.title, '緊急地震速報 2/2 #2');
      expect(_present(_cwa(concurrency: '1|1')).title, '地震速報 #2');
    });

    test('a final report and a cancel keep their own report text', () {
      expect(
        _present(_trem(serial: 6, flags: 3, concurrency: '1|2')).title,
        '緊急地震速報 1/2 #6(最終)',
      );
      expect(
        _present(
          LiveUpdatePush.parse('t|1|e|$_ts|1|2|4|$_origin|||||||||0|2|2')!,
        ).title,
        '取消報 2/2 #2(取消)',
      );
    });

    test('the same title on both layouts, and never in the chip', () {
      final shared = _present(
        _trem(flags: 1, concurrency: '1|2'),
        local: _local(4),
      );
      final alone = _present(_trem(flags: 1), local: _local(4));
      // One title: native code sets it as the content title for the
      // BigTextStyle and MetricStyle layouts alike, collapsed or not.
      expect(shared.title, '緊急地震速報 1/2 #3');
      expect(shared.lines, alone.lines);
      expect(shared.metrics.subText, alone.metrics.subText);
      expect(
        (shared.chip as LiveUpdateCountdown).arrival,
        (alone.chip as LiveUpdateCountdown).arrival,
      );
    });
  });

  group('kind and colour', () {
    test('a cancel is grey whatever else it says', () {
      final p = _present(_trem(flags: 1 | 4));
      expect(p.kind, LiveUpdateKind.cancelled);
      expect(p.fields.kindColor, 0xFF48484A);
    });

    test('an alert is red, from either source', () {
      expect(_present(_trem(flags: 1, rk: '1')).fields.kindColor, 0xFFFF0000);
      expect(_present(_cwa(flags: 1)).fields.kindColor, 0xFFFF0000);
    });

    test('a forecast: CWA orange; TREM yellow when usable, else blue', () {
      expect(_present(_cwa()).fields.kindColor, 0xFFFFAA00);
      expect(_present(_trem(rk: '3')).fields.kindColor, 0xFFFFC800);
      expect(_present(_trem(rk: '2')).fields.kindColor, 0xFF003264);
      expect(_present(_trem(mag: '1.0')).fields.kindColor, 0xFF003264);
      expect(_present(_trem(rk: '')).fields.kindColor, 0xFF003264);
    });

    test('the tint lifts the navy and the grey, as the Android cards do', () {
      expect(_present(_cwa()).accent, 0xFFFFAA00);
      expect(_present(_trem(flags: 1)).accent, 0xFFFF0000);
      expect(_present(_trem(rk: '3')).accent, 0xFFFFC800);
      expect(_present(_trem(rk: '2')).accent, 0xFF4A8FE7);
      expect(_present(_trem(mag: '1.0')).accent, 0xFF4A8FE7);
      expect(_present(_trem(flags: 4)).accent, 0xFF8E8E93);
    });
  });

  group('precision', () {
    test('RK and the M1.0 placeholder', () {
      expect(precisionOf(_trem(rk: '4')), LiveUpdatePrecision.usable);
      expect(precisionOf(_trem(rk: '3')), LiveUpdatePrecision.usable);
      expect(precisionOf(_trem(rk: '2')), LiveUpdatePrecision.low);
      expect(precisionOf(_trem(rk: '1')), LiveUpdatePrecision.low);
      expect(
        precisionOf(_trem(rk: '2', mag: '1.0')),
        LiveUpdatePrecision.assumed,
      );
    });

    test('none for a cancel, no RK, or CWA', () {
      expect(precisionOf(_trem(flags: 4)), isNull);
      expect(precisionOf(_trem(rk: '')), isNull);
      expect(precisionOf(_cwa()), isNull);
    });
  });

  group('maximum estimate', () {
    test('is the field as sent: empty is a dash, 0 is 0級', () {
      expect(_present(_trem(max: '')).fields.maxEstimate, '—');
      expect(_present(_trem(max: '0')).fields.maxEstimate, '0級');
      expect(_present(_trem(max: '6')).fields.maxEstimate, '5強');
    });

    test('colours its square by its own level', () {
      expect(_present(_trem(max: '8')).maxMarkerColor, 0xFFC00000);
      expect(_present(_trem(max: '')).maxMarkerColor, 0xFF48484A);
    });
  });

  group('local intensity', () {
    test('CWA: the app estimate', () {
      expect(_present(_cwa(), local: _local(6)).fields.localIntensity, '5強');
    });

    test('TREM: the higher of the app estimate and the local NSSPE', () {
      expect(
        _present(
          _trem(localNsspe: '5'),
          local: _local(3),
        ).fields.localIntensity,
        '5弱',
      );
      expect(
        _present(
          _trem(localNsspe: '2'),
          local: _local(4),
        ).fields.localIntensity,
        '4級',
      );
    });

    test('no source parameters: the local NSSPE alone, 0 undetermined', () {
      expect(
        _present(
          _trem(mag: '1.0', localNsspe: '3'),
          local: _local(6),
        ).fields.localIntensity,
        '3級',
      );
      expect(
        _present(_trem(mag: '1.0'), local: _local(6)).fields.localIntensity,
        '—',
      );
    });

    test('an estimate of 0 is 0級, not a dash', () {
      expect(_present(_trem(), local: _local(0)).fields.localIntensity, '0級');
    });

    test('no position: TREM falls back to the local NSSPE, else a dash', () {
      final noPosition = presentLiveUpdate(
        _trem(localNsspe: '4'),
        _zh,
        now: _now,
        local: null,
      );
      expect(noPosition.fields.localIntensity, '4級');
      expect(
        presentLiveUpdate(
          _cwa(),
          _zh,
          now: _now,
          local: null,
        ).fields.localIntensity,
        '—',
      );
    });

    test('the local NSSPE rings the block and relabels it', () {
      final p = _present(_trem(localNsspe: '5'));
      expect(p.fields.ring, isTrue);
      expect(p.tile.ringed, isTrue);
      expect(p.fields.localLabel, '所在地・即時');
      expect(_present(_trem()).fields.localLabel, '所在地預估');
    });
  });

  group('the intensity block', () {
    const scale = {
      0: (0xFF9E9E9E, 0xFFFFFFFF, '0', '級'),
      1: (0xFF003264, 0xFFFFFFFF, '1', '級'),
      2: (0xFF0064C8, 0xFFFFFFFF, '2', '級'),
      3: (0xFF1E9632, 0xFFFFFFFF, '3', '級'),
      4: (0xFFFFC800, 0xFF000000, '4', '級'),
      5: (0xFFFF9600, 0xFF000000, '5', '弱'),
      6: (0xFFFF6400, 0xFF000000, '5', '強'),
      7: (0xFFFF0000, 0xFFFFFFFF, '6', '弱'),
      8: (0xFFC00000, 0xFFFFFFFF, '6', '強'),
      9: (0xFF9600C8, 0xFFFFFFFF, '7', '級'),
    };
    for (final MapEntry(key: level, value: expected) in scale.entries) {
      test('level $level', () {
        final tile = _present(_cwa(), local: _local(level)).tile;
        expect(tile.background, expected.$1);
        expect(tile.foreground, expected.$2);
        expect(tile.digit, expected.$3);
        expect(tile.suffix, expected.$4);
      });
    }

    test('undetermined is a grey dash', () {
      final tile = presentLiveUpdate(_cwa(), _zh, now: _now, local: null).tile;
      expect(tile.digit, '—');
      expect(tile.suffix, '');
      expect(tile.background, 0xFF48484A);
    });
  });

  group('the countdown chip', () {
    test('counts to the app estimate arrival, then reads 抵達', () {
      final chip = _present(_trem(), local: _local(3, seconds: 20)).chip;
      chip as LiveUpdateCountdown;
      expect(chip.arrival, _originTime.add(const Duration(seconds: 20)));
      expect(chip.arrivedText, '抵達');
    });

    test('未提供 without source parameters, an epicentre or a position', () {
      for (final p in [
        _present(_trem(mag: '1.0')),
        _present(_trem(lat: '', lng: '')),
        presentLiveUpdate(_trem(), _zh, now: _now, local: null),
      ]) {
        expect((p.chip as LiveUpdateChipText).text, '未提供');
      }
    });

    test('取消 on a cancel', () {
      expect((_present(_trem(flags: 4)).chip as LiveUpdateChipText).text, '取消');
    });
  });

  group('TREM notes (§3.1)', () {
    String? note(LiveUpdatePush push, {int? local = 3}) =>
        _present(push, local: local == null ? null : _local(local)).fields.note;

    test('⓪ a cancel, before everything', () {
      expect(
        note(_trem(flags: 1 | 2 | 4, max: '9', localNsspe: '7')),
        '剛剛的緊急地震速報已被取消',
      );
    });

    test('① the final report of an alert', () {
      expect(note(_trem(flags: 1 | 2, max: '9')), '請注意今後的資訊。');
      expect(note(_trem(flags: 2)), isNull);
    });

    test('② a maximum estimate of 6弱 or above', () {
      expect(
        note(_trem(max: '7', firstAlert: '3', flags: 1)),
        '緊急地震速報的特別警報，請注意自身安全。',
      );
      expect(note(_trem(max: '6')), isNot('緊急地震速報的特別警報，請注意自身安全。'));
    });

    test('③ the event first alert report', () {
      expect(
        note(_trem(flags: 1 | 8, firstAlert: '3', localNsspe: '6')),
        '緊急地震速報已發布，請警惕強烈震動。',
      );
    });

    test('④ the local NSSPE above the app estimate, naming the NSSPE', () {
      expect(
        note(_trem(localNsspe: '5', flags: 8), local: 3),
        '因檢測到較大的加速度，故預估震度 5弱。',
      );
      // Equal is not above.
      expect(
        note(_trem(localNsspe: '3', flags: 8), local: 3),
        '根據即時數據，直接估算的預估震度。',
      );
    });

    test('④ counts the app estimate as 0 without source parameters', () {
      expect(
        note(_trem(mag: '1.0', localNsspe: '3', flags: 8), local: 6),
        '因檢測到較大的加速度，故預估震度 3級。',
      );
    });

    test('④ counts no position as 0', () {
      expect(
        presentLiveUpdate(
          _trem(localNsspe: '2'),
          _zh,
          now: _now,
          local: null,
        ).fields.note,
        '因檢測到較大的加速度，故預估震度 2級。',
      );
    });

    test('⑤ an NSSPE observation', () {
      expect(note(_trem(flags: 8)), '根據即時數據，直接估算的預估震度。');
    });

    test('⑥ ⑦ below usable precision, by the maximum estimate', () {
      expect(note(_trem(rk: '2', max: '3')), '根據即時數據，直接估算的預估震度。');
      expect(note(_trem(rk: '1', max: '')), '僅使用了有限數量的觀測點，地震震央的精度可能較低。');
      expect(note(_trem(rk: '1', max: '0')), '僅使用了有限數量的觀測點，地震震央的精度可能較低。');
    });

    test('⑧ an alert that matched nothing else', () {
      expect(note(_trem(flags: 1, firstAlert: '1')), '緊急地震速報已發布，請警惕強烈震動。');
    });

    test('nothing for a usable forecast with nothing to say', () {
      expect(note(_trem()), isNull);
    });
  });

  group('how long a card stays', () {
    test('an ended card stays until the user clears it', () {
      final ended = _present(_trem(action: 'e'), local: _local(3, seconds: 1));
      expect(ended.ended, isTrue);
      expect(ended.timeoutAt, isNull);
      // Its last content, the arrival included.
      expect(
        ended.title,
        _present(_trem(), local: _local(3, seconds: 1)).title,
      );
      expect(ended.chip, isA<LiveUpdateCountdown>());
    });

    test('everything before the end is live, a cancel and a final too', () {
      for (final push in [_trem(), _trem(flags: 4), _trem(flags: 2)]) {
        final p = _present(push);
        expect(p.ended, isFalse);
        expect(p.timeoutAt, _now.add(liveUpdateTimeout));
      }
    });

    test('a live card stays past its latest push, each push moving it on', () {
      expect(_present(_trem()).timeoutAt, _now.add(liveUpdateTimeout));
      final later = _now.add(const Duration(minutes: 4));
      expect(
        _present(_trem(), now: later).timeoutAt,
        later.add(liveUpdateTimeout),
      );
    });

    test('a final report is an update like any other', () {
      // The server sends it as `u` and ends the event later, with the rest.
      expect(
        _present(_trem(flags: 2), local: _local(3, seconds: 20)).timeoutAt,
        _now.add(liveUpdateTimeout),
      );
    });

    test('outlasts two lost keepalives, not more', () {
      // Keepalives come every 60 s; the third is due at 180 s.
      expect(liveUpdateTimeout, greaterThan(const Duration(seconds: 180)));
      expect(liveUpdateTimeout, lessThan(const Duration(seconds: 240)));
    });

    test('no cutoff from origin: drawable until the earthquake is too old', () {
      for (final push in [_trem(), _trem(flags: 2), _trem(action: 'e')]) {
        expect(_present(push).expiresAt, _originTime.add(liveUpdateMaxAge));
      }
      final late = _originTime.add(const Duration(minutes: 8));
      expect(_present(_trem(), now: late).expiresAt.isAfter(late), isTrue);
    });

    test('too old to be going is half the native store\'s memory', () {
      // LiveUpdateStore.RETENTION_MS, an hour: a push this old is refused
      // before the store is asked, so a pruned entry lets nothing back in.
      expect(liveUpdateMaxAge * 2, const Duration(hours: 1));
    });
  });

  group('other languages', () {
    test('English writes the split levels with signs', () {
      final p = _present(
        _trem(flags: 1 | 8, localNsspe: '5'),
        l10n: lookupAppLocalizations(const Locale('en')),
      );
      expect(p.title, 'Emergency earthquake alert #3');
      expect(p.subText, 'TREM · Usable precision');
      expect(p.lines[1], 'Here · live 5− · ■ Max estimate 4');
      expect(p.tile.suffix, '−');
    });

    test('every language fills every line', () {
      for (final locale in AppLocalizations.supportedLocales) {
        final l10n = lookupAppLocalizations(locale);
        for (final push in [
          _trem(flags: 1 | 8, localNsspe: '5'),
          _trem(flags: 4),
          _trem(mag: '1.0', localNsspe: '3'),
          _cwa(flags: 1),
        ]) {
          final p = _present(push, l10n: l10n);
          expect(p.title.trim(), isNotEmpty, reason: '$locale');
          for (final line in p.lines) {
            expect(line.trim(), isNotEmpty, reason: '$locale');
          }
        }
      }
    });
  });

  group('the Android 17 metric layout', () {
    /// Each metric as `label value`, a countdown as `label ⏱+Ns`.
    List<String> metricsOf(LiveUpdatePresentation p) => [
      for (final metric in p.metrics.metrics)
        switch (metric.value) {
          LiveUpdateMetricText(:final text) => '${metric.label} $text',
          LiveUpdateMetricCountdown(:final arrival, :final arrivedText) =>
            '${metric.label} ⏱+${arrival.difference(_originTime).inSeconds}s'
                '→$arrivedText',
        },
    ];

    test('CWA alert 0', () {
      final p = _present(_cwa(), local: _local(4, seconds: 28));
      expect(p.title, '地震速報 #2');
      expect(p.metrics.subText, '氣象署 · 花蓮縣近海 M6.6');
      expect(metricsOf(p), ['所在地預估 4級', '抵達 ⏱+28s→抵達', '最大預估 5弱']);
      expect(p.metrics.criticalIndex, 1);
    });

    test('TREM alarm, the local township overridden by NSSPE', () {
      final p = _present(
        LiveUpdatePush.parse(
          't|1|u|$_ts|1|3|9|$_origin|22.78|121.38|臺東縣近海|6.2|20|4|5|2|5',
        )!,
        local: _local(3, seconds: 8),
      );
      expect(p.title, '緊急地震速報 #3');
      expect(p.metrics.subText, 'TREM · 精度可用 · 臺東縣近海 M6.2');
      expect(metricsOf(p), ['所在地・即時 5弱', '抵達 ⏱+8s→抵達', '最大預估 5弱']);
    });

    test('TREM placeholder: no source parameters', () {
      final p = _present(
        LiveUpdatePush.parse(
          't|1|u|$_ts|1|1|8|$_origin|23.99|121.60|花蓮縣|1.0|10|2|3||3',
        )!,
      );
      expect(p.title, '地震速報 #1');
      expect(p.metrics.subText, 'TREM · 假定震源 · 無震源參數推定');
      expect(metricsOf(p), ['所在地・即時 3級', '抵達 未提供', '最大預估 3級']);
    });

    test('TREM cancel', () {
      final p = _present(
        LiveUpdatePush.parse('t|1|e|$_ts|1|2|4|$_origin|||||||||0')!,
      );
      expect(p.title, '取消報 #2(取消)');
      expect(p.metrics.subText, 'TREM');
      expect(metricsOf(p), ['所在地預估 —', '抵達 取消', '最大預估 —']);
    });

    test('CWA cancel', () {
      final p = _present(_cwa(flags: 4));
      expect(p.title, '取消報 #2(取消)');
      expect(p.metrics.subText, '氣象署');
      expect(metricsOf(p), ['所在地預估 —', '抵達 取消', '最大預估 —']);
    });

    test('an arrival already past still hands native the countdown', () {
      // Native compares it with the device clock at the moment it draws, and
      // shows 抵達 from then on — the same instant the four-line chip uses.
      final p = _present(
        _cwa(),
        local: _local(4, seconds: 1),
        now: _originTime.add(const Duration(seconds: 30)),
      );
      final arrival = p.metrics.metrics[1].value as LiveUpdateMetricCountdown;
      expect(arrival.arrival, _originTime.add(const Duration(seconds: 1)));
      expect(arrival.arrivedText, '抵達');
    });

    test('always three metrics in the same places, in every language', () {
      for (final locale in AppLocalizations.supportedLocales) {
        final l10n = lookupAppLocalizations(locale);
        for (final push in [
          _trem(flags: 1 | 8, localNsspe: '5'),
          _trem(flags: 4),
          _trem(mag: '1.0', localNsspe: '3'),
          _cwa(flags: 1),
        ]) {
          final p = _present(push, l10n: l10n);
          expect(p.metrics.metrics, hasLength(LiveUpdateMetrics.count));
          expect(p.metrics.metrics[1].label, l10n.liveUpdateArrivalLabel);
          expect(p.metrics.metrics[2].label, l10n.liveUpdateMaxEstimate);
          for (final metric in p.metrics.metrics) {
            expect(metric.label.trim(), isNotEmpty, reason: '$locale');
          }
        }
      }
    });
  });
}
