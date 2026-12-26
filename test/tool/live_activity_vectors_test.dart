/// The shared Live Activity / Live Update test vectors,
/// `test/fixtures/live_activity/payload_vectors.json`, and the one place
/// they are generated.
///
/// The notify server (Go), the iOS widget (Swift) and this app (Dart and
/// Kotlin) all test against that one file, so it has to be both right and
/// byte-stable. What it pins:
///
/// - each vector's §2 string (notify-server-go `docs/LIVE_ACTIVITY_PAYLOAD.md`
///   §6), its Android `lu` form, and the fields it parses to;
/// - the display the spec's §3 / §3.1 rules give, in Taiwan Chinese. What does
///   not depend on where the device is, is written out by hand below from the
///   spec, so the file is not the app checking itself;
/// - what does depend on it — the app's own local estimate, the local
///   intensity, the S-wave arrival, and the TREM note (④ compares the local
///   NSSPE with the app's estimate) — **computed** here by the app's real
///   [estimateLocalShaking] over the real `assets/travel_time.json.Z`, at
///   花蓮縣花蓮市's centroid as the real `assets/location.json.Z` gives it.
///   Nobody types those numbers. Where §6 states a note outright, the
///   computed one is checked against it.
///
/// This test fails when the file differs from what it generates.
/// `tool/gen/live_activity_vectors.sh` rewrites the file instead. Output is
/// deterministic: keys sorted, two-space indent, Chinese unescaped, one
/// trailing newline.
library;

import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:dpip/core/geo/town/town_directory.dart';
import 'package:dpip/core/models/lat_lng.dart';
import 'package:dpip/features/earthquake/data/eew/seismic_travel_time_source.dart';
import 'package:dpip/features/earthquake/domain/eew/eew.dart';
import 'package:dpip/features/earthquake/domain/eew/eew_local_estimate.dart';
import 'package:dpip/features/earthquake/domain/eew/seismic_travel_time.dart';
import 'package:flutter_test/flutter_test.dart';

const String vectorsPath = 'test/fixtures/live_activity/payload_vectors.json';

/// Set to `1` to rewrite [vectorsPath] instead of checking it.
const String writeVariable = 'DPIP_WRITE_LIVE_ACTIVITY_VECTORS';

/// The fixed test location: 花蓮縣花蓮市.
const String locationCode = '970';

/// §2.1 and §2.2, in order.
const List<String> tremFields = [
  'version',
  'serial',
  'flags',
  'originTime',
  'lat',
  'lng',
  'epicenter',
  'magnitude',
  'depth',
  'rk',
  'maxEstimate',
  'firstAlertSerial',
  'localNsspe',
  'sequence',
  'concurrent',
];
const List<String> cwaFields = [
  'version',
  'serial',
  'flags',
  'originTime',
  'lat',
  'lng',
  'epicenter',
  'magnitude',
  'depth',
  'maxEstimate',
  'sequence',
  'concurrent',
];

/// The fields a sender that predates §9.5 leaves off the end: 序號 and 同時數.
const List<String> _lateFields = ['sequence', 'concurrent'];

const String _disclaimer = '最終結果應以氣象署發布之內容為準';
const String _localEstimate = '所在地預估';
const String _localRealtime = '所在地・即時';

/// §3.1's texts.
const String _noteCancelled = '剛剛的緊急地震速報已被取消';
const String _noteFinal = '請注意今後的資訊。';
const String _noteSevere = '緊急地震速報的特別警報，請注意自身安全。';
const String _noteAlert = '緊急地震速報已發布，請警惕強烈震動。';
const String _noteDirect = '根據即時數據，直接估算的預估震度。';
const String _noteLowPrecision = '僅使用了有限數量的觀測點，地震震央的精度可能較低。';

/// A note §6 states for a vector; [_open] where it leaves the note to the
/// location.
const Object _open = Object();

/// One vector as the spec states it; the location-dependent part is filled
/// in by [_estimate].
final class _Vector {
  const _Vector({
    required this.name,
    required this.title,
    required this.provider,
    required this.eventId,
    required this.action,
    required this.d,
    required this.display,
    this.specNote = _open,
  });

  final String name;
  final String title;
  final String provider;
  final String eventId;
  final String action;
  final String d;

  /// Everything the display shows that does not depend on the location.
  final Map<String, Object?> display;

  /// The note §6 states, checked against the computed one; [_open] when §6
  /// leaves it to the location.
  final Object? specNote;
}

const List<_Vector> _vectors = [
  _Vector(
    name: 'trem-usable',
    title: '精度可用',
    provider: 'trem',
    eventId: '1150000123',
    action: 'u',
    d: '1|3|0|1795888105|23.95|121.71|花蓮縣近海|5.8|20|4|4||0',
    specNote: null,
    display: {
      'kind': '地震速報',
      'kindColor': '#ffc800',
      'report': '#3',
      'source': 'TREM',
      'precision': '精度可用',
      'epicenter': '花蓮縣近海',
      'magnitude': 'M5.8',
      'depth': '20 km',
      'maxEstimate': '4級',
      'ring': false,
      'localLabel': _localEstimate,
      'disclaimer': _disclaimer,
    },
  ),
  _Vector(
    name: 'trem-low-undetermined',
    title: '精度低、震度未定',
    provider: 'trem',
    eventId: '1150000123',
    action: 'u',
    d: '1|1|0|1795888105|23.95|121.71|花蓮縣近海|4.6|10|1|||0',
    specNote: _noteLowPrecision,
    display: {
      'kind': '地震速報',
      'kindColor': '#003264',
      'report': '#1',
      'source': 'TREM',
      'precision': '精度低',
      'epicenter': '花蓮縣近海',
      'magnitude': 'M4.6',
      'depth': '10 km',
      'maxEstimate': '—',
      'ring': false,
      'localLabel': _localEstimate,
      'disclaimer': _disclaimer,
    },
  ),
  _Vector(
    name: 'trem-no-source-parameters',
    title: '無震源參數推定',
    provider: 'trem',
    eventId: '1150000123',
    action: 'u',
    d: '1|1|8|1795888105|23.99|121.60|花蓮縣|1.0|10|2|3||3',
    specNote: '因檢測到較大的加速度，故預估震度 3級。',
    display: {
      'kind': '地震速報',
      'kindColor': '#003264',
      'report': '#1',
      'source': 'TREM',
      'precision': '假定震源',
      'epicenter': '無震源參數推定',
      'magnitude': 'M—',
      'depth': '— km',
      'maxEstimate': '3級',
      'ring': true,
      'localLabel': _localRealtime,
      'disclaimer': _disclaimer,
    },
  ),
  _Vector(
    name: 'trem-local-nsspe',
    title: '所在地被 nsspe 蓋過',
    provider: 'trem',
    eventId: '1150000123',
    action: 'u',
    d: '1|3|9|1795888105|22.78|121.38|臺東縣近海|6.2|20|4|5|2|5',
    display: {
      'kind': '緊急地震速報',
      'kindColor': '#ff0000',
      'report': '#3',
      'source': 'TREM',
      'precision': '精度可用',
      'epicenter': '臺東縣近海',
      'magnitude': 'M6.2',
      'depth': '20 km',
      'maxEstimate': '5弱',
      'ring': true,
      'localLabel': _localRealtime,
      'disclaimer': _disclaimer,
    },
  ),
  _Vector(
    name: 'trem-severe',
    title: '6弱以上',
    provider: 'trem',
    eventId: '1150000123',
    action: 'u',
    d: '1|4|1|1795888105|23.85|121.62|花蓮縣壽豐鄉近海|7.1|15|4|8|2|0',
    specNote: _noteSevere,
    display: {
      'kind': '緊急地震速報',
      'kindColor': '#ff0000',
      'report': '#4',
      'source': 'TREM',
      'precision': '精度可用',
      'epicenter': '花蓮縣壽豐鄉近海',
      'magnitude': 'M7.1',
      'depth': '15 km',
      'maxEstimate': '6強',
      'ring': false,
      'localLabel': _localEstimate,
      'disclaimer': _disclaimer,
    },
  ),
  _Vector(
    name: 'trem-final',
    title: '最終報',
    provider: 'trem',
    eventId: '1150000123',
    action: 'u',
    d: '1|6|3|1795888105|23.85|121.62|花蓮縣壽豐鄉近海|7.1|15|4|8|2|0',
    specNote: _noteFinal,
    display: {
      'kind': '緊急地震速報',
      'kindColor': '#ff0000',
      'report': '#6(最終)',
      'source': 'TREM',
      'precision': '精度可用',
      'epicenter': '花蓮縣壽豐鄉近海',
      'magnitude': 'M7.1',
      'depth': '15 km',
      'maxEstimate': '6強',
      'ring': false,
      'localLabel': _localEstimate,
      'disclaimer': _disclaimer,
    },
  ),
  _Vector(
    name: 'trem-cancel',
    title: '取消報',
    provider: 'trem',
    eventId: '1150000123',
    action: 'e',
    d: '1|2|4|1795888105|||||||||0',
    specNote: _noteCancelled,
    display: {
      'kind': '取消報',
      'kindColor': '#48484a',
      'report': '#2(取消)',
      'source': 'TREM',
      'precision': null,
      'epicenter': '—',
      'magnitude': 'M—',
      'depth': '— km',
      'maxEstimate': '—',
      'ring': false,
      'localLabel': _localEstimate,
      'disclaimer': _disclaimer,
    },
  ),
  _Vector(
    name: 'trem-max-estimate-zero',
    title: '最大預估 0',
    provider: 'trem',
    eventId: '1150000123',
    action: 'u',
    d: '1|2|0|1795888105|24.50|121.90|宜蘭縣外海|4.0|30|3|0||0',
    display: {
      'kind': '地震速報',
      'kindColor': '#ffc800',
      'report': '#2',
      'source': 'TREM',
      'precision': '精度可用',
      'epicenter': '宜蘭縣外海',
      'magnitude': 'M4.0',
      'depth': '30 km',
      'maxEstimate': '0級',
      'ring': false,
      'localLabel': _localEstimate,
      'disclaimer': _disclaimer,
    },
  ),
  _Vector(
    name: 'cwa-alert',
    title: 'CWA 緊急地震速報',
    provider: 'cwa',
    eventId: '1150000124',
    action: 'u',
    d: '1|2|1|1795888105|23.95|121.71|花蓮縣近海|6.6|10|5',
    specNote: null,
    display: {
      'kind': '緊急地震速報',
      'kindColor': '#ff0000',
      'report': '#2',
      'source': '氣象署',
      'precision': null,
      'epicenter': '花蓮縣近海',
      'magnitude': 'M6.6',
      'depth': '10 km',
      'maxEstimate': '5弱',
      'ring': false,
      'localLabel': _localEstimate,
      'disclaimer': null,
    },
  ),
  _Vector(
    name: 'trem-two-quakes',
    title: '同一鄉鎮同時兩個地震（序號／同時數，§9.5）',
    provider: 'trem',
    eventId: '1150000125',
    action: 'u',
    d: '1|3|9|1795888105|22.78|121.38|臺東縣近海|6.2|20|4|5|2|5|1|2',
    display: {
      'kind': '緊急地震速報',
      'kindColor': '#ff0000',
      'report': '#3',
      'source': 'TREM',
      'precision': '精度可用',
      'epicenter': '臺東縣近海',
      'magnitude': 'M6.2',
      'depth': '20 km',
      'maxEstimate': '5弱',
      'ring': true,
      'localLabel': _localRealtime,
      'disclaimer': _disclaimer,
    },
  ),
];

/// §2.3: empty is undetermined (—), 0 is "not felt" (0級).
String levelText(int? level) => switch (level) {
  null => '—',
  5 => '5弱',
  6 => '5強',
  7 => '6弱',
  8 => '6強',
  9 => '7級',
  _ => '$level級',
};

/// The §2 string as typed fields: ints, decimals, strings, null for empty.
/// A string without 序號|同時數 (a sender before §9.5) reads them as null.
Map<String, Object?> parse(String provider, String d) {
  final names = provider == 'trem' ? tremFields : cwaFields;
  final raw = d.split('|');
  expect(
    raw.length,
    anyOf(names.length, names.length - _lateFields.length),
    reason: d,
  );
  final parsed = <String, Object?>{};
  for (var i = 0; i < names.length; i++) {
    final value = i < raw.length ? raw[i] : '';
    parsed[names[i]] = value.isEmpty
        ? null
        : switch (names[i]) {
            'lat' || 'lng' || 'magnitude' => double.parse(value),
            'epicenter' => value,
            _ => int.parse(value),
          };
  }
  final flags = parsed['flags']! as int;
  return {
    ...parsed,
    'alert': flags & 1 != 0,
    'final': flags & 2 != 0,
    'cancel': flags & 4 != 0,
    'hasNsspe': flags & 8 != 0,
  };
}

/// §3: 「序號/同時數」 after the kind while 同時數 is 2 or more; nothing for 1,
/// for an empty field, or for a 序號 past 同時數.
String? _concurrency(Map<String, Object?> parsed) {
  final sequence = parsed['sequence'] as int?;
  final concurrent = parsed['concurrent'] as int?;
  if (sequence == null || concurrent == null || concurrent < 2) return null;
  if (sequence < 1 || sequence > concurrent) return null;
  return '$sequence/$concurrent';
}

/// §3.1, as the spec writes it.
String? _tremNote(Map<String, Object?> parsed, int? appEstimate) {
  final rk = parsed['rk'] as int?;
  final maxEstimate = parsed['maxEstimate'] as int?;
  final localNsspe = parsed['localNsspe'] as int? ?? 0;
  final alert = parsed['alert']! as bool;
  final lowPrecision = rk == 1 || rk == 2;
  if (parsed['cancel']! as bool) return _noteCancelled;
  if ((parsed['final']! as bool) && alert) return _noteFinal;
  if (maxEstimate != null && maxEstimate >= 7) return _noteSevere;
  if (parsed['firstAlertSerial'] != null &&
      parsed['serial'] == parsed['firstAlertSerial']) {
    return _noteAlert;
  }
  if (localNsspe > (appEstimate ?? 0)) {
    return '因檢測到較大的加速度，故預估震度 ${levelText(localNsspe)}。';
  }
  if (parsed['hasNsspe']! as bool) return _noteDirect;
  if (lowPrecision && maxEstimate != null && maxEstimate > 0) {
    return _noteDirect;
  }
  if (lowPrecision) return _noteLowPrecision;
  if (alert) return _noteAlert;
  return null;
}

/// The location-dependent part of the display, by the spec's §3 and §3.1,
/// with the app's estimate from its own [estimateLocalShaking].
Map<String, Object?> _estimate(
  String provider,
  Map<String, Object?> parsed,
  LatLng observer,
  SeismicTravelTimeTable table,
) {
  final cancel = parsed['cancel']! as bool;
  final lat = parsed['lat'] as double?;
  final lng = parsed['lng'] as double?;
  final magnitude = parsed['magnitude'] as double?;
  final depth = parsed['depth'] as int?;
  final origin = parsed['originTime']! as int;
  final noSource = magnitude == 1.0;

  EewLocalEstimate? estimate;
  if (!cancel &&
      !noSource &&
      lat != null &&
      lng != null &&
      magnitude != null &&
      depth != null) {
    estimate = estimateLocalShaking(
      Eew(
        agency: provider,
        id: 'vector',
        serial: parsed['serial']! as int,
        status: 0,
        isFinal: false,
        info: EewInfo(
          time: origin * 1000,
          longitude: lng,
          latitude: lat,
          depth: depth.toDouble(),
          magnitude: magnitude,
          location: parsed['epicenter'] as String? ?? '',
          max: 0,
        ),
      ),
      observer,
      table: table,
    );
  }

  final appEstimate = estimate?.scale;
  int? local;
  if (cancel) {
    local = null;
  } else if (provider == 'cwa') {
    local = appEstimate;
  } else {
    final nsspe = parsed['localNsspe'] as int? ?? 0;
    final observed = nsspe > 0 ? nsspe : null;
    local = noSource
        ? observed
        : (appEstimate == null
              ? observed
              : (observed == null || appEstimate >= observed
                    ? appEstimate
                    : observed));
  }

  final Object arrival;
  if (cancel) {
    arrival = '取消';
  } else if (estimate == null) {
    arrival = '未提供';
  } else {
    arrival = origin * 1000 + estimate.sArrival.inMilliseconds;
  }

  return {
    'appEstimateLevel': appEstimate,
    'sWaveTravelMs': estimate?.sArrival.inMilliseconds,
    'localLevel': local,
    'localIntensity': levelText(local),
    'arrival': arrival,
    'note': provider == 'trem' ? _tremNote(parsed, appEstimate) : null,
  };
}

Object? _sorted(Object? value) => switch (value) {
  final Map<String, Object?> map => SplayTreeMap<String, Object?>.from({
    for (final entry in map.entries) entry.key: _sorted(entry.value),
  }),
  final List<Object?> list => [for (final item in list) _sorted(item)],
  _ => value,
};

/// The whole file, as written.
String generate(SeismicTravelTimeTable table, TownDirectory directory) {
  final town = directory.byCode(locationCode)!;
  final observer = LatLng(town.lat, town.lng);
  final document = {
    'about':
        'Shared test vectors for the DPIP earthquake Live Activity (iOS) and '
        'Live Update (Android) payload: notify-server-go '
        'docs/LIVE_ACTIVITY_PAYLOAD.md §2 (format), §3 and §3.1 (display), '
        '§6 (vectors). Each vector gives the §2 string `d`, its Android FCM '
        'data value `lu` (`<source t|c>|<eventId>|<action u|e>|<ts>|<d>`, §5; '
        '`ts` is the sending time in unix seconds, strictly increasing per '
        'event; here originTime + 10 + the vector\'s index, so the vectors '
        'in file order are in send order), the '
        'fields it parses to (empty = null; a string without the last two, '
        '序號 and 同時數, reads them as null), and the display in Taiwan '
        'Chinese at `location`. `expected.kind` is the kind alone; '
        '`expected.concurrency` is the 「序號/同時數」 shown after it, or null '
        'when nothing is. `expected.arrival` is the S-wave arrival at '
        '`location` in unix milliseconds, or the literal text shown instead '
        '(未提供, 取消). `expected.appEstimateLevel`, `sWaveTravelMs`, '
        '`localLevel`, `localIntensity`, `arrival` and `note` depend on the '
        "location and are computed with DPIP's estimateLocalShaking over "
        'assets/travel_time.json.Z; every other expected value is written '
        'from the spec. Generated by tool/gen/live_activity_vectors.sh — do '
        'not edit by hand.',
    'format': 'dpip-live-activity-payload-vectors',
    'formatVersion': 1,
    'fields': {'cwa': cwaFields, 'trem': tremFields},
    'language': 'zh-Hant-TW',
    'location': {
      'code': town.code,
      'name': '${town.cityName}${town.townName}',
      'lat': town.lat,
      'lng': town.lng,
      'source': 'assets/location.json.Z',
    },
    'travelTimeTable': 'assets/travel_time.json.Z',
    'vectors': [
      for (final (index, vector) in _vectors.indexed)
        () {
          final parsed = parse(vector.provider, vector.d);
          final located = _estimate(vector.provider, parsed, observer, table);
          final ts = (parsed['originTime']! as int) + 10 + index;
          if (!identical(vector.specNote, _open)) {
            expect(located['note'], vector.specNote, reason: vector.name);
          }
          return {
            'name': vector.name,
            'title': vector.title,
            'provider': vector.provider,
            'd': vector.d,
            'lu':
                '${vector.provider == 'trem' ? 't' : 'c'}|${vector.eventId}|'
                '${vector.action}|$ts|${vector.d}',
            'luPrefix': {
              'source': vector.provider == 'trem' ? 't' : 'c',
              'eventId': vector.eventId,
              'action': vector.action,
              'ts': ts,
            },
            'parsed': parsed,
            'expected': {
              ...vector.display,
              'concurrency': _concurrency(parsed),
              ...located,
            },
          };
        }(),
    ],
  };
  return '${const JsonEncoder.withIndent('  ').convert(_sorted(document))}\n';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('payload_vectors.json is exactly what the spec and the real '
      'estimator give', () async {
    final text = generate(
      await const SeismicTravelTimeSource().load(),
      await TownDirectory.load(),
    );
    final file = File(vectorsPath);
    if (Platform.environment[writeVariable] == '1') {
      file
        ..createSync(recursive: true)
        ..writeAsStringSync(text);
    }
    expect(
      file.readAsStringSync(),
      text,
      reason: 'regenerate with tool/gen/live_activity_vectors.sh',
    );
  });
}
